# CUDA 编程与访存优化

上一小节「GPU 架构与多卡系统」讲的是硬件：SM 的内部结构、线程束（warp）如何被调度、分支发散如何浪费 SIMD 通道、片上与片外存储各级的带宽差距。本小节换到程序员这一侧：CUDA 把这套硬件抽象成什么样子，怎样把一个串行循环改写成核函数，以及——占全部篇幅一半以上的——怎样让访存模式配合硬件而不是对抗硬件。关于线程束为什么是 32、发散为什么以线程束为粒度、占用率怎么算，本小节只做交叉引用，不重复展开。张量核心与异步矩阵乘流水是下一小节的内容；单个算子（GEMM、attention）的调优属于「算子与核函数优化」一节，本小节停在编程模型和通用访存技术这一层。

## CUDA 编程模型与存储层次

### CUDA 平台与工具链

**CUDA**（compute unified device architecture）在 2006 年发布时解决的是一件很具体的事：在它之前，想用图形硬件做通用计算，必须把数组伪装成纹理、把计算伪装成绘制；CUDA 把「启动大量轻量线程」这件事直接做成了 C/C++ 的语言扩展。今天说「CUDA」通常指三层东西的叠加：

- **编程模型**（programming model）：线程层次、存储空间、同步原语这一套抽象，以及 `__global__`、`__shared__`、`<<<>>>` 这些语言扩展。
- **软件栈**：底层是 CUDA 驱动（driver，负责显存与上下文管理、命令提交），上面是 CUDA 运行时（runtime，`cudaMalloc`/`cudaMemcpy`/`cudaLaunchKernel` 这一层 API），再上面是数学库（cuBLAS、cuFFT、cuDNN、NCCL 等）和 CUDA-X 加速库，最上面对接 PyTorch、TensorFlow 这类框架。
- **工具链**：`nvcc`（基于 LLVM 构建）负责把一个 `.cu` 文件里混写的主机代码与设备代码分开——主机部分交给系统的 C++ 编译器，设备部分编译成 **PTX**（parallel thread execution，一种虚拟指令集）并进一步编译或在运行时即时编译（JIT）成实际架构的机器码 **SASS**。配套工具与 CPU 世界一一对应：`cuobjdump --dump-ptx/--dump-sass` 看反汇编，`cuda-gdb` 可以直接单步调试 GPU 上的代码，`nvprof`/Nsight Systems/Nsight Compute 做性能剖析。

从操作系统的角度看，这一整套的落点非常朴素：GPU 看起来像「一台完整的计算机」，但代码和数据都是 CPU 送过去的，数据搬运由 DMA 完成，命令提交则由用户态驱动通过 `ioctl` 和 `mmap` 把命令缓冲区交给内核驱动。`cudaMemcpy`、`cudaMalloc`、核函数启动绝大部分最终都落在 `ioctl` 上。关于设备如何被抽象、运行时如何管理核函数和内存池，见「AI加速器」一节的「抽象硬件模型与异构编程」与「核函数编程与运行时管理」。

### 主机-设备程序的标准流程

一个最小的 CUDA 程序有五个固定动作。以向量加法 $C = A + B$ 为例：

```cuda
// 设备代码：核函数
__global__ void VecAdd(const float* A, const float* B, float* C, int n) {
    int i = blockIdx.x * blockDim.x + threadIdx.x;
    if (i < n) C[i] = A[i] + B[i];          // 越界保护
}

// 主机代码
void VecAddCUDA(const float* hA, const float* hB, float* hC, int n) {
    size_t bytes = n * sizeof(float);
    float *dA, *dB, *dC;
    cudaMalloc(&dA, bytes);                                  // ② 设备端分配
    cudaMalloc(&dB, bytes);
    cudaMalloc(&dC, bytes);
    cudaMemcpy(dA, hA, bytes, cudaMemcpyHostToDevice);       // ③ 主机 → 设备
    cudaMemcpy(dB, hB, bytes, cudaMemcpyHostToDevice);
    int threads = 256;
    int blocks  = (n + threads - 1) / threads;               // 向上取整
    VecAdd<<<blocks, threads>>>(dA, dB, dC, n);              // ④ 启动核函数
    cudaMemcpy(hC, dC, bytes, cudaMemcpyDeviceToHost);       // ⑤ 设备 → 主机
    cudaFree(dA); cudaFree(dB); cudaFree(dC);                // ⑥ 回收
}
```

（① 是主机侧用 `malloc`/`new` 分配并初始化数据。）这个骨架值得逐条看清楚：

- `__global__` 表示「由主机调用、在设备上执行」，返回类型必须是 `void`，传进去的所有指针必须指向设备内存。另有 `__device__`（设备调用、设备执行）和 `__host__`（默认，主机调用、主机执行）两个限定符，`__host__ __device__` 可以同时生成两份代码。
- `cudaMalloc(&dA, bytes)` 返回的是**设备指针**。它在主机代码里是一个不能解引用的数值：写 `dA[0] = 1.0f` 不是编译错误却是运行时崩溃。这一点是初学者最常见的坑。
- `<<<blocks, threads>>>` 叫**执行配置**（execution configuration）。完整形式是 `<<<gridDim, blockDim, sharedBytes, stream>>>`，第三个参数是动态共享内存的字节数，第四个是流。
- **核函数启动是异步的**：`VecAdd<<<...>>>` 这一行把命令塞进流里就立刻返回，主机可以继续干别的事。上面代码之所以看起来「同步」，是因为紧跟着的 `cudaMemcpy` 在同一个流里，它会等前面的核函数做完；如果要显式等待，用 `cudaDeviceSynchronize()`。核函数没有返回值，错误要靠 `cudaGetLastError()` 查。
- 主机与设备的地址空间默认是**完全分离**的：设备代码不能访问主机内存，主机代码不能访问设备内存。这不是软件约定而是物理事实——在板级集成的系统里，两者是两块独立的 DRAM，中间隔着 PCIe。

最后一条也是这个流程最大的性能陷阱。一个常被讲课人用亲身经历强调的现象是：把某个算子搬到 GPU 上，单看核函数快了几十倍，端到端却一点没快，甚至更慢——因为每次调用都要把数据经 PCIe 搬过去、算完再搬回来。数量级对比很直白：PCIe 5.0 ×16 单向约 32 GB/s（双向 64 GB/s），而 H100 访问自己的 HBM 是 3.35 TB/s，差一百倍。所以工程上的铁律是：**数据一旦上了显存就尽量留在显存里**，把一连串算子都在设备上做完再取结果，而不是一个算子一个来回。要想真的把搬运代价藏起来，需要流和异步拷贝，见下一个主题。

### 线程、线程块与网格

CUDA 用三级（Hopper 之后四级）层次组织并行性：

| 层次 | 含义 | 协作能力 | 硬件对应 |
| --- | --- | --- | --- |
| 线程（thread） | 最小逻辑执行单位 | 私有寄存器与局部内存 | SIMD 通道（lane） |
| 线程束（warp） | 32 个连续线程 | 锁步执行、束内洗牌 | SIMD 指令的一次发射 |
| 线程块（block / CTA） | 一组线程，最多三维 | 共享内存 + `__syncthreads()` | 整块驻留在**同一个** SM |
| 线程块簇（cluster） | Hopper 起，一组协作的块 | 分布式共享内存、跨块同步 | 相邻的若干 SM |
| 网格（grid） | 一次核函数启动的全部块，最多三维 | 只共享全局内存 | 整个 GPU |

注意线程束**不是** CUDA 语言的一部分——`threadIdx` 里找不到它——但它是硬件的调度单位，会从性能上「泄漏」出来。本小节后面讲的合并访存和存储体冲突，全部是以线程束为单位分析的。线程束与细粒度多线程、块调度与占用率，见小节 1 的「SIMT 执行模型与线程调度」。

核函数里能读到四组内置变量：`threadIdx`（块内线程坐标）、`blockIdx`（网格内块坐标）、`blockDim`（块的尺寸）、`gridDim`（网格的尺寸），都是 `dim3` 类型（三个 `unsigned`，未指定的维度默认为 1）。**全局线程编号**由块坐标和块内坐标合成。一维情形：

$$i = \texttt{blockIdx.x} \times \texttt{blockDim.x} + \texttt{threadIdx.x}$$

举个数：`blockDim.x = 4`、`gridDim.x = 8`，那么 `blockIdx.x == 4`、`threadIdx.x == 0` 的线程全局编号是 $4 \times 4 + 0 = 16$；整个网格覆盖 $0 \ldots 31$。二维情形两个方向各算一次：

$$\texttt{row} = \texttt{blockIdx.y} \times \texttt{blockDim.y} + \texttt{threadIdx.y}, \quad
\texttt{col} = \texttt{blockIdx.x} \times \texttt{blockDim.x} + \texttt{threadIdx.x}$$

真实的二维数据在内存里仍然是一维的，一般按行主序（row-major）存放，所以还要再展平一次：`Image[row][col]` 的实际地址是 `Image[row * width + col]`。一个 $1080 \times 1920$ 的灰度图，用 $16 \times 16$ 的线程块处理，主机侧写成

```cuda
dim3 block(16, 16, 1);
dim3 grid((1920 + 15) / 16, (1080 + 15) / 16, 1);   // = (120, 68, 1)
process<<<grid, block>>>(img, 1920, 1080);
```

$68 \times 16 = 1088 > 1080$，所以最后一行块里有线程越界——这正是核函数里 `if (row < h && col < w)` 那句守卫的意义。只要网格尺寸用了向上取整，守卫就是必需的，忘了就是越界写。反过来，**也允许网格里的线程数超过数据量**，守卫让多出来的线程直接退出；由于分支条件只依赖块号或连续的线程号，这种守卫通常只让最后一个线程束发散，代价可以忽略。

`dim3` 的三维只是为了让高维数据的下标计算自然一些，硬件上没有三维的概念：块内线程按 `x` 最快、然后 `y`、然后 `z` 的顺序线性化，再按 32 切成线程束。这一点在分析访存和发散时必须记住——`threadIdx.x` 相邻的线程才在同一个线程束里，`threadIdx.y` 相邻的不一定。

块的大小是个真实的权衡量，而且必须是 32 的整数倍（否则最后一个线程束有通道空转）。常见取值是 128、256、512。块太大，单块的寄存器和共享内存需求高，一个 SM 上装不下几个块，可调度的线程束就少；块太小，块内协作的余地小，启动与同步开销占比升高。并且**线程块的数量应当明显多于 SM 数**，这样既能喂满所有 SM，又能让一个块结束后立刻有下一个补上。具体的占用率算法见小节 1 的「发散消除与延迟掩盖」。

### CUDA 内存空间与限定符

核函数能触及的存储空间有五六种，各有自己的限定符、作用域和寿命：

| 空间 | 限定符 | 位置 | 作用域 | 寿命 | 典型容量 | 读写 |
| --- | --- | --- | --- | --- | --- | --- |
| 寄存器（register） | 无（自动变量） | 片上 | 单线程 | 线程 | 256 KB/SM（全 SM 合计） | 读写 |
| 局部内存（local） | 无（溢出或动态下标数组） | 片外，经 L1/L2 缓存 | 单线程 | 线程 | 受全局内存限制 | 读写 |
| 共享内存（shared） | `__shared__` | 片上，与 L1 共用 | 线程块 | 块 | 最多 228 KB/SM（H100） | 读写 |
| 全局内存（global） | `__device__` 或 `cudaMalloc` | 片外 HBM/GDDR | 全网格 + 主机 | 应用 | 数十至上百 GB | 读写 |
| 常量内存（constant） | `__constant__` | 片外，有专用常量缓存 | 全网格，主机可写 | 应用 | 64 KB | 核函数内只读 |
| 纹理/表面内存 | 纹理对象 | 片外，有纹理缓存 | 全网格 | 应用 | — | 核函数内只读（表面可写） |

几个容易误解的点：

- **自动变量默认进寄存器**。核函数里写 `float sum = 0.0f;`、`int i = ...;`，编译器把它们分配在寄存器里，一个周期就能访问。
- **核函数内声明的数组是线程私有的**，编译器会尽量放进寄存器；但寄存器不可索引，一旦下标是运行时计算出来的、或者数组太大放不下，它就会被放到**局部内存**里。「局部内存」这个名字有误导性：它根本不是一种内存，而是全局内存里为每个线程划出的一块私有区域，只是地址由编译器解析、存操作会缓存在 L1。寄存器溢出（register spilling）就是这么发生的，代价是额外的访存流量和指令数。
- **`__shared__` 是程序员自己管的缓存**。它和 L1 数据缓存共用同一块片上 SRAM，容量可以在两者之间划分。它的价值不只是「快」，更在于它是块内线程**通信**的唯一低延迟手段：一个线程写进去的值，`__syncthreads()` 之后别的线程能读到。
- 共享内存既可以静态声明（`__shared__ float tile[32][32];`），也可以动态分配（核函数里写 `extern __shared__ float s[];`，容量由执行配置的第三个参数给出）。
- **常量内存** 物理上在片外，但有一条带专用缓存的只读通路，而且对「一个线程束的 32 个线程读同一个地址」这种广播模式做了优化，适合放卷积核系数、超参数这类小而被反复读的数据。

另外，主机侧的内存也分两种。普通的 `malloc` 得到的是**可分页内存**（pageable memory），操作系统可以把它换出去，所以 DMA 引擎不能直接对它操作——`cudaMemcpy` 实际上要先在内部的固定缓冲区里中转一次。`cudaHostAlloc`/`cudaMallocHost` 得到的是**固定内存**（pinned / page-locked memory），不会被换出，可以直接 DMA。固定内存不仅拷贝更快，而且是异步拷贝 `cudaMemcpyAsync` 真正并发执行的**前提条件**；代价是它占用的是物理内存，分配太多会把整个系统拖垮。

### GPU 存储层次与访存延迟

把各级存储的容量、延迟、带宽排在一起，才能解释为什么优化访存比优化算术重要得多。以 H100 级别的硬件为参考：

| 层级 | 容量 | 延迟（周期） | 相对带宽（以 HBM 为 1） |
| --- | --- | --- | --- |
| 寄存器 | ~256 KB/SM | 1–2 | — |
| 共享内存 / L1 | ~256 KB/SM | 20–30 | ~13 |
| L2 | ~50 MB/GPU | ~200 | ~3 |
| HBM（全局内存） | 80–96 GB | 200–1000（常引 400–800） | 1（H100 约 3.35 TB/s） |

**存疑**：各份资料给出的周期数相差不小。有的资料说寄存器约 1 周期、共享内存约 5 周期、全局内存约 500 周期；有的说共享内存约 20 周期、全局内存 400–800 周期；H100 级别的数据则给出共享内存 20–30、L2 约 200、HBM 200–1000。差异来源是是否算上地址计算与指令发射、是否有竞争、以及不同代际的实际差别。可以确定的是**量级关系**：寄存器 $\sim 1$，片上 SRAM $\sim 10^1$，L2 $\sim 10^2$，HBM $\sim 10^2$ 到 $10^3$ 个周期，寄存器与全局内存之间差约两个数量级。写程序时用量级而不是具体数字做判断。

延迟和带宽不是两件独立的事，它们被**在途字节数**（bytes in flight）绑在一起，这就是小里特尔法则（Little's law）在访存上的形态：

$$\text{有效带宽} \approx \frac{\text{同时在途的字节数}}{\text{访存延迟}}$$

有一组在 H800 上做的实测很好地印证了这条关系。方法是写一个极简的 CUDA 程序，只做访存，通过调整线程块数量、块大小和访存足迹，让数据分别落在 L1、L2 和全局内存里，再用「足迹 ÷ 延迟」估算带宽，与实测对比：

| 配置 | 在途字节数 | 层级 | 实测延迟 | 估算带宽 | 实测带宽 |
| --- | --- | --- | --- | --- | --- |
| 1 块 × 128 线程 | 512 B | L1 | 20.95 ns | 24.4 GB/s | 22.76 GB/s |
| 1 块 × 128 线程 | 512 B | 全局 | 181.96 ns | 2.81 GB/s | 2.62 GB/s |
| 132 块 × 128 线程 | 66 KB | L1 | 25.92 ns | 2607 GB/s | 2428 GB/s |
| 132 块 × 128 线程 | 66 KB | 全局 | 190.51 ns | 354 GB/s | 319 GB/s |
| 264 块 × 1024 线程 | 1.03 MB | L1 | 189.6 ns | 5703 GB/s | 5309 GB/s |
| 264 块 × 1024 线程 | 1.03 MB | 全局 | 445.14 ns | 2429 GB/s | 2251 GB/s |

（估算值取 $\text{线程数} \times 4\,\text{B} / \text{延迟}$，误差 7%–15%。）这张表能读出三件事。第一，**单个线程块只能跑出几个 GB/s**，离硬件峰值差三个数量级——不是硬件不行，是在途数据太少。第二，提高并发（**线程级并行**，TLP，这里体现为更多块、更大块，也就是提高占用率）几乎线性地提高带宽：从 512 B 在途到 1 MB 在途，全局内存带宽从 2.6 GB/s 涨到 2251 GB/s。第三，并发拉满之后还能继续靠**指令级并行**（ILP）往上推：手工展开循环、改用 128 位的向量化访存（`float4`），让每个线程同时有更多未完成的访存请求在途，在同一占用率下把有效带宽推到约 75% 的理论上限（SOL，speed of light）。注意延迟本身随并发上升而变大（181.96 ns → 445.14 ns），这是排队效应，但带宽的增长远远盖过它。

一个随手可算的估算：假设充分并行时全局访存延迟约 400 ns，264 个线程块每块一次读写连续 4 KB，那么在途字节数是 $264 \times 4\,\text{KB} \approx 1.03\,\text{MB}$，有效带宽 $\approx 1.03\,\text{MB} / 400\,\text{ns} \approx 2.64$ TB/s——正好接近 H800 的 HBM 峰值。这个 4 KB 也不是随便取的：半精度推理里单个注意力头的一个 KV page（`block_size × head_dim × 2` 字节）常常正是这个量级。

曲线上还有两个拐点需要认识。当一个线程块的访存足迹超过 L1 容量时，流量开始外溢到 L2；当整个核函数的数据总量超过 L2 容量时，流量外溢到 HBM，带宽台阶式下降。另外，Ampere 和 Hopper 的 L2 采用**分区架构**，一块 L2 被切成若干分区挂在不同的裸片区域上，于是「近端 L2」和「远端 L2」的延迟并不相同——同样命中 L2，跨分区访问要慢一截。这是为什么后面讲到的持久化核函数会花力气调整分块的遍历顺序。

归根结底，这一节的结论和 CPU 上的存储层次优化是同一条：**提高局部性，让数据尽量留在高带宽低延迟的层级里**。差别在于 GPU 把这件事做得更极端——它给程序员一块可以手工管理的共享内存（而 CPU 的 L1 是硬件自动管的），同时它的并发度高到必须显式地凑够在途字节数才能喂饱总线。关于局部性本身的分类与度量，见「存储层次」一节的「存储层次与局部性」；关于用计算强度判断一个算子是否受带宽限制，见小节 1 的「GPU 的硬件层次与算力上限」。

## 同步、流与跨平台编程

### 块内屏障与原子操作

CUDA 的同步原语少得出奇，这不是设计缺陷，而是编程模型的选择：**同步的代价与同步的范围成正比**，所以 CUDA 只提供便宜的那几种。

**`__syncthreads()`** 是块内屏障（barrier）。一个线程执行到它就挂起，直到同一个块内所有线程都到达，之后一起继续。它同时承担两个职责：控制流的会合，以及**内存可见性**——屏障之前所有线程对共享内存和全局内存的写，在屏障之后对块内其他线程可见。典型用法是「协作装载 → 屏障 → 使用」：

```cuda
__shared__ float tile[TILE];
tile[threadIdx.x] = input[base + threadIdx.x];   // 各线程装载自己那份
__syncthreads();                                  // 等所有人装载完
float v = tile[threadIdx.x + 1];                  // 现在可以读别人装载的数据
```

漏掉这个屏障是 CUDA 最高频的 bug 之一，而且它的症状极其恶劣：在小规模数据上可能「碰巧」正确，因为同一个线程束里的 32 个线程本来就是锁步的，`TILE` 不超过 32 时错误不显现；数据一大就随机出错。反过来，`__syncthreads()` **必须被块内所有线程执行**：如果把它写在一个发散的 `if` 分支里，部分线程永远到不了屏障，行为未定义（实践中通常是挂死）。

**原子操作**（atomic operation）解决的是另一类问题：多个线程更新同一个地址。CUDA 提供 `atomicAdd`、`atomicSub`、`atomicExch`、`atomicMin/Max`、`atomicInc/Dec`、`atomicAnd/Or/Xor` 和 `atomicCAS`，既可作用于全局内存，也可作用于共享内存，返回旧值。它们在不同代际上的实现差别很大：共享内存上的 `atomicAdd` 在 Tesla 到 Kepler 上要靠一个「加锁-读-改-写-条件分支重试」的指令序列（`LDSLK`/`IADD`/`STSCUL`/`BRA` 循环）软件模拟，Maxwell 之后才有原生的 `ATOMS.ADD` 单指令；对应的 PTX 是 `atom.shared.add.u32`。原子操作的代价取决于**束内冲突度**（intra-warp conflict degree）——一个线程束里有多少个线程更新同一个地址，取值 1 到 32。冲突度为 1 时这些更新可以并发完成；冲突度为 $k$ 时更新被串行化，耗时大致是基础时间加上 $k$ 倍的冲突时间。如何用私有化把冲突度降下来，见本小节第三个主题。

线程束层面还有一类更便宜的原语：`__syncwarp()`（束内屏障）、`__shfl_sync()` 系列（束内寄存器洗牌，不经共享内存直接在通道间交换数据）、`__ballot_sync()`/`__any_sync()`/`__all_sync()`（投票）。它们在写归约、扫描、排序时非常有用，见「并发与并行编程」一节的「GPU 上的归约、扫描与排序」。

### 为什么线程块之间不能互等

CUDA 没有网格级的屏障，这是整个模型最重要的约束。原因在小节 1 讲块调度时已经出现过：**线程块之间假定没有依赖，可以以任意顺序执行**。正因为有这条假设，同一份二进制才能在 SM 数量不同的 GPU 上正确运行（这叫**透明可伸缩性**，transparent scalability）——块多于 SM 时排队，块少于 SM 时有 SM 闲着，程序都对。

于是下面这段代码是错的：

```cuda
// 线程块 0                           // 线程块 1
/* 干活 */                           while (atomicAdd(&myFlag, 0) == 0) { }
atomicAdd(&myFlag, 1);               /* 干活 */
```

如果 GPU 资源只够驻留一个块，而调度器先放了块 1，块 1 会在那个空转循环里永远等待块 0，而块 0 永远拿不到资源——死锁。硬件层面不做网格级屏障有两个理由：一是在核心数很多的 GPU 上实现全局屏障的硬件代价高；二是只要块数超过「SM 数 × 每 SM 可驻留块数」，全局屏障天然会死锁。

注意一个微妙的区别：**块之间用原子操作做互斥是合法的，用原子操作做定序不合法**。比如下面这个直方图是完全正确的代码：

```cuda
atomicAdd(&counts[A[i]], 1);     // 每个块都这么干
```

原子性保证计数不丢，但它不要求任何块先于任何块执行，所以调度器仍然可以任意排序。相反，上面那个旗标的例子要求「块 0 先于块 1」，这就违反了假设。

需要全局同步时，标准办法是**用核函数边界当屏障**：把计算拆成多次核函数调用，同一个流里前一个核函数的所有线程结束后、后一个才开始，而核函数启动的硬件与软件开销很低。并行归约就是典型：第一个核函数每个块把自己那段归约成一个部分和写回全局内存，第二个核函数再归约这些部分和，各级代码完全一样，直到只剩一个值。这种「分解成多次启动」的写法既正确又简单，应当作为默认选择。只有在启动开销真的成为瓶颈、或者需要跨迭代保持片上状态时，才考虑后面会提到的常驻核函数那类打破抽象的写法。

### 设备同步与事件

主机侧的同步有三级粒度：

- `cudaDeviceSynchronize()`：阻塞主机，直到该设备上所有已提交的工作完成。最粗，调试时方便，生产代码里用多了会毁掉所有重叠。
- `cudaStreamSynchronize(stream)`：只等一个流。
- **事件**（event）：`cudaEventCreate` 创建，`cudaEventRecord(ev, stream)` 在流里插一个标记，`cudaEventSynchronize(ev)` 等这个标记被越过，`cudaEventElapsedTime(&ms, start, stop)` 算两个事件之间的时间。事件还能做跨流依赖：`cudaStreamWaitEvent(s2, ev)` 让流 2 等流 1 里记录的事件。

事件的第二个用途是**正确地计时**。因为核函数启动是异步的，用主机的 `clock()` 包住一次核函数启动，量到的只是提交命令的时间（几微秒），毫无意义。正确的做法是在核函数前后各记一个事件，用 `cudaEventElapsedTime` 读差值；或者在主机计时前后都调 `cudaDeviceSynchronize()`。另外，第一次启动某个核函数包含 JIT 编译与上下文初始化的开销，基准测试必须先做若干次预热（warm-up）再计时。

### 流与异步执行

**流**（stream，OpenCL 里叫命令队列）是一串按提交顺序执行的操作。同一个流里的操作严格有序，不同流之间没有顺序约束，因此可以并发。不指定流时所有操作进默认流。

流的主要用途是让**传输与计算重叠**。现代 GPU 上拷贝引擎（copy engine，即 DMA）和 SM 是独立的硬件单元，而且高端卡有两个方向各自独立的拷贝引擎，所以「GPU 在算第 $k$ 块数据」和「DMA 在搬第 $k+1$ 块数据」完全可以同时发生。要做到这一点需要三个条件：主机内存是固定内存、用 `cudaMemcpyAsync` 而不是 `cudaMemcpy`、拷贝与核函数提交到**不同的流**。

收益可以估算。设总传输时间为 $t_T$，总核函数执行时间为 $t_E$。串行执行是 $t_T + t_E$。把工作切成 $n$ 份分到 $n$ 个流里（每份数据量 $D/n$、块数 $B/n$），稳态下较长的那一项被完全占满，较短的那一项只剩下头尾一份露在外面：

$$T_{n} \approx \max(t_T,\, t_E) + \frac{\min(t_T,\, t_E)}{n}$$

也就是资料里常写成两种情形的那个式子：核函数主导（$t_E \ge t_T$）时是 $t_E + t_T/n$，传输主导（$t_T > t_E$）时是 $t_T + t_E/n$。举个具体的：一段视频要逐帧处理，6 帧的传输共 6 ms，计算共 12 ms。串行是 18 ms。切成 3 个流（每流 2 帧），计算主导，$12 + 6/3 = 14$ ms，省掉 22%。切成 6 个流是 $12 + 1 = 13$ ms，接近下界 12 ms，但再切下去收益递减而管理开销上升。

流的代价不能忽略：固定内存占用物理内存；切得太碎会让每个核函数的网格变小、SM 吃不饱；多流共用 SM 资源时可能互相挤占寄存器和共享内存；老版本的默认流（legacy default stream）与其他流之间有隐式同步，容易制造出意料之外的串行化（新的 per-thread default stream 行为不同）。另外，一次拷贝如果只用了双向链路的一个方向，实测带宽往往只有标称值的一半——PCIe 是全双工的，但程序常常只往一个方向喂数据。异步核函数的同步与正确性验证，见「算子与核函数优化」一节的「异步核函数的同步与验证」。

### 统一内存与 CPU-GPU 协同计算

显式的 `cudaMalloc` + `cudaMemcpy` 把数据位置的管理完全压在程序员头上。**统一内存**（unified memory，CUDA 6.0 引入）提供另一条路：

```cuda
cudaMallocManaged(&data, bytes);   // 主机和设备用同一个指针
memcpy(data, input, bytes);        // 主机直接写
gpu_kernel<<<blocks, threads>>>(data, ...);
cudaDeviceSynchronize();
// 主机可以直接读 data
```

底层机制分两代。CUDA 6.0 时代靠的是**统一虚拟地址**（UVA）加上在核函数启动/结束时的整块页面迁移。Pascal 之后 GPU 支持**页错误**（page fault），于是迁移变成真正的按需（on-demand）——GPU 访问一个还在主机侧的页会触发缺页，驱动把这一页搬过来。按需迁移带来两个新能力：一是**显存超配**，数据总量可以超过显存容量；二是细粒度协同。CUDA 8.0 和 Pascal/Volta 进一步提供了 **CPU-GPU 缓存一致性**和**系统级原子操作**（`atomicAdd_system`），CPU 线程和 GPU 线程可以对同一个变量做原子更新。OpenCL 2.0 的对应物是共享虚拟内存（SVM）里的 `CL_MEM_SVM_FINE_GRAIN_BUFFER` 加 `CL_MEM_SVM_ATOMICS` 和 C++11 原子；HSA/C++AMP 则直接用普通 `malloc` 加平台原子。

有了这些，CPU 和 GPU 的协同有三种典型模式：

- **数据划分**（data partitioning）：同一个数据并行任务，一部分元素给 CPU 线程、一部分给 GPU 线程块，各算各的，最后合并。
- **粗粒度任务划分**：把一条流水线的不同阶段分给不同设备，阶段之间用粗粒度同步。
- **细粒度任务划分**：CPU 和 GPU 在同一个数据结构上交替或并发工作，靠系统级原子和一致性内存协调。

几个被实测过的例子能说明收益的量级。**贝塞尔曲面**（Bézier surface，$4\times4$ 控制点的双三次张量积曲面）的计算天然按「小块」划分：静态划分时主机按固定比例把一部分小块分给 CPU 线程，GPU 算其余的；在 Jetson TX1（4 个 ARMv8 核 + 2 个 SMX）上，$300\times300$ 的曲面相比纯 GPU 快 17%，在 AMD Kaveri（4 CPU 核 + 8 GPU CU）上最多快 47%。动态划分则更漂亮——用统一内存里的一个计数器当工作队列，每个线程块（以及每个 CPU 线程）自己用 `atomicAdd_system` 领下一块：

```cuda
while (true) {
    if (threadIdx.x == 0)
        my_tile = atomicAdd_system(tile_num, 1);   // tile_num 在统一内存里
    __syncthreads();
    if (my_tile >= number_of_tiles) break;
    /* 处理 my_tile */
}
```

这段代码里 CPU 线程和 GPU 线程块在抢同一个计数器，负载自动均衡，不需要事先猜比例。**矩阵原地补齐**（in-place padding，为了对齐和近方阵转置而给每行插入填充元素）是另一个例子：传统上只能异地做（分配新矩阵再搬），有了一致性内存和相邻同步（adjacent synchronization，用一组标志位协调 CPU 与 GPU 各自的临时区），就能原地完成，$4000\times4000$ 的矩阵在 TX1 上比纯 GPU 快 29%。**流压缩**（stream compaction，按谓词筛掉数组里的元素并把剩下的压实）在 TX1 上快 25%，在 Kaveri 上最多快 82%。**广度优先搜索**（BFS）的收益来自另一个角度：BFS 的前沿（frontier）大小在迭代间变化极大，小前沿（纽约路网上常常只有几十到几百个结点）根本填不满 GPU，此时在 CPU 上做反而更快；按前沿大小动态选设备，整体快约 15%。

统一内存和协同计算都不是免费的午餐，有三条实践上的告诫。第一，**设备越多不一定越快**：带宽型负载在 Kaveri 上加满 4 个 CPU 线程未必优于加 2 个，CPU 线程会和 GPU 抢同一条内存总线。第二，统一内存的缺页迁移有真实开销，在追求极致性能的算子开发里，人们仍然倾向于显式控制数据流向，以便用流把搬运藏起来。第三，显存超配会抖动（thrashing）——两个都接近显存容量的模型轮流跑时，页面来回迁移，两边都慢，而且还要固定大量主机内存；这种情况下换更小的模型或更多的卡才是正解，见小节 1 的「NVLink 与多卡 GPU 系统」。

### 跨平台 GPU 编程与性能可移植性

同一个向量加法在四种模型里长得很像：

```c
// CUDA
__global__ void VecAdd(float* a, float* b, float* c, int n) {
    int i = blockDim.x * blockIdx.x + threadIdx.x;
    if (i < n) c[i] = a[i] + b[i];
}
// OpenCL（ARM Mali、Intel 等）
__kernel void VecAdd(__global float* a, __global float* b, __global float* c, int n) {
    int gid = get_global_id(0);
    if (gid < n) c[gid] = a[gid] + b[gid];
}
// Metal（Apple）
kernel void VecAdd(device float* a [[buffer(0)]], device float* b [[buffer(1)]],
                   device float* c [[buffer(2)]], uint gid [[thread_position_in_grid]]) {
    c[gid] = a[gid] + b[gid];
}
```

术语对照表是读跨平台代码的第一道门槛：

| 概念 | CUDA | OpenCL | AMD / ROCm | Metal |
| --- | --- | --- | --- | --- |
| 网格 | grid | NDRange | grid | grid |
| 线程块 | block / CTA | work-group | workgroup | threadgroup |
| 线程 | thread | work-item | work-item | thread |
| 锁步执行组 | warp（32） | sub-group | wavefront（64） | SIMD group |
| 块内暂存 | shared memory | local memory | LDS | threadgroup memory |
| 线程私有 | local memory | private memory | — | thread memory |
| 核函数限定符 | `__global__` | `__kernel` | `__global__`（HIP） | `kernel` |

**ROCm**（Radeon Open Computing platform，2016 年发布）是 AMD 对标 CUDA 的开放栈，相当大程度上兼容 CUDA——HIP 的 API 几乎是 CUDA API 的逐一映射，`hipify` 工具可以自动翻译大部分源码。硬件侧 AMD 在 2020 年把架构线拆成 CDNA（计算）和 RDNA（图形）；2023 年的 MI300X 把计算拆到多个**加速器复合芯片**（XCD）上，每个 XCD 物理上有 40 个 CDNA 3 计算单元（CU）、启用 38 个，带一个 4 MB 的二级缓存，8 个 XCD 合计 304 个 CU，对外仍呈现为单个 GPU；每个 CU 有 4 个 SIMD 单元，CU 调度器每周期从 4 个 SIMD 中选一个发射。最关键的差别是 **wavefront 是 64 线程而不是 32**，这直接改变所有以锁步组为单位的推理。

这就引出**性能可移植性**（performance portability）与接口可移植性的分野。一个很好的教学案例是天数智芯的 BI-V150：它的 CoreX 栈提供 CUDA 兼容的设备接口，PyTorch 里照样写 `device="cuda:0"` 和 `torch.cuda.synchronize()`，Triton 核函数源码不用改就能跑。但是：

- 它的架构是 ivcore11，**NVIDIA 的二进制不能直接运行**，必须用它自己的编译器后端重新编译。
- 实验环境报告的 **warp 大小是 64**。于是 Triton 生成的布局属性变成 `threadsPerWarp = [16, 4]`（一个 64 线程的 warp 排成 $16\times4$）、`warpsPerCTA = [2, 2]`（四个 warp 以 $2\times2$ 协作处理一个输出块），CTA 线程数 = `num_warps × 64`。所有按 32 推出来的分块对齐、归约树形状都要重算。
- 在 NVIDIA 上调出来的最优分块尺寸、`num_stages`、`num_warps` **不能直接搬过来**，必须在目标平台上重新扫参。

所以结论是：API 兼容、源码可移植、性能可移植是三件不同的事，前两件可以靠软件栈解决，第三件必须靠在目标硬件上重新调优（或者靠自动调优，如 Triton 的 `@triton.autotune`）。FlagOS 这类统一软件栈（通用算子库 FlagGems、统一编译器 FlagTree、统一通信库 FlagCX）正是试图把「访存合并、算子融合、分块选择」这类优化自动化，从而降低跨厂商的迁移成本。关于生态差距本身，见「AI加速器」一节的「智能计算软件栈与生态差距」。

最后一个值得记住的观察来自 Metal 上的一个现场演示：同一个「数组乘常数」的操作，在小数组上 CPU 明显更快——并行化带来的收益还抵不过核函数启动与数据传输的固定开销；数组规模涨到百万、上亿元素时 GPU 才反超，在最大的缓冲区上（2018 年的 Intel 集成 GPU）比单线程 CPU 快了接近七倍。这个交叉点的存在是所有 GPU 编程的前提：**GPU 不是更快的 CPU，而是在足够大的并行度下才划算的吞吐机器**。

## 合并访存与共享内存分块

### 合并访存的条件与有效数据比例

全局内存是用 DRAM 实现的，而 DRAM 的物理特性是：访问任何一个地址，都会有一整段连续位置被 DRAM 芯片里的多个传感器并行读出，然后以**突发**（burst）的方式传给处理器。GPU 的内存控制器把这件事具体化成固定粒度的**总线事务**：访问必须按总线宽度对齐，低位地址被屏蔽掉。

走一遍最小的例子。假设总线宽度是 32 字节（256 位），一个线程读 4 字节的 `X[0]`，目标地址 `0x1234`：

```
目标地址： 0x00001234
总线掩码： 0xFFFFFFE0      （屏蔽低 5 位）
实际事务： 0x00001220      （返回 0x1220–0x123F 这 32 字节）
```

硬件把整整 32 字节拖回来，而这个线程只要其中 4 字节，**28 字节纯属陪跑，带宽浪费 87.5%**。有效数据比例只有 $4/32 = 12.5\%$。

**合并访存**（memory coalescing）就是硬件对这件事的补救：它会把同一条访存指令在一个线程束里产生的 32 个地址拦下来分析，落在同一个 32 字节区间内的访问合并成一次事务。于是

```cuda
int tmp = X[blockIdx.x * blockDim.x + threadIdx.x];
```

这种「线程 $i$ 读元素 $i$」的映射，32 个线程读 128 连续字节，如果首地址按 128 字节对齐，就只需 4 次 32 字节事务（或者说一条 128 字节的缓存行），有效数据比例 100%。如果没对齐，同样的 128 字节会跨 5 个区间，多出一次事务，效率降到 $4/5 = 80\%$。

反过来看跨步访问的代价。设元素是 4 字节，线程 $i$ 访问 `A[i * s]`。一个 32 字节区间装 8 个元素，所以：

- $s = 1$：32 个线程覆盖 4 个区间，效率 100%。
- $s = 2$：覆盖 8 个区间，效率 50%。
- $s \ge 8$：每个线程都落在自己的区间里，需要 32 次事务，取回 1024 字节而只用 128 字节，**效率 12.5%，带宽损失 8 倍**；若按 128 字节缓存行算，损失可达 32 倍。

这就是为什么小节 1 里提到的那个改写——把 `map[row*1920+col]` 换成等价的 `map[row+col*1080]`——会让性能掉一个数量级：前者同一线程束的 32 个线程访问连续地址，后者相隔 1080 个元素。

矩阵乘的朴素实现是同一个陷阱的更隐蔽版本。考虑

```cuda
__global__ void matmul_naive(int M, int N, int K, const float* A, const float* B, float* C) {
    const uint x = blockIdx.x * blockDim.x + threadIdx.x;
    const uint y = blockIdx.y * blockDim.y + threadIdx.y;
    if (x < M && y < N) {
        float tmp = 0.0f;
        for (int i = 0; i < K; ++i) tmp += A[x * K + i] * B[i * N + y];
        C[x * N + y] = tmp;
    }
}
```

块内线程按 `x` 最快线性化，所以 `(threadIdx.x, threadIdx.y) = (0,0)` 和 `(1,0)` 在同一个线程束里。第 $i=0$ 次迭代，它们分别读 `A[0*K+0]` 和 `A[1*K+0]`，即 $A_{0,0}$ 和 $A_{1,0}$——行主序下这两个元素相隔 $K$ 个元素，根本不相邻，而且每次迭代都如此。用 `ncu` 剖析这个核函数会直接报出「uncoalesced memory access」和很低的内存吞吐。

修法不改算法，只改线程到坐标的映射：改用一维线程块，让线程束内相邻的线程共享同一个 `x`（同一行 A）而 `y` 不同（相邻列 B）：

```cuda
const int x = blockIdx.x * BLOCKSIZE + (threadIdx.x / BLOCKSIZE);
const int y = blockIdx.y * BLOCKSIZE + (threadIdx.x % BLOCKSIZE);
```

这样 A 的那次读变成束内广播（32 个线程读同一地址，硬件可以一次读完广播给所有通道），B 的那次读变成完全合并。实测内存吞吐提高约 10 倍，核函数执行时间也降到约十分之一。**一行映射的改写换来十倍**——这是合并访存值得花力气的最好证明。

实践上可以归纳成一条口诀：**把 `threadIdx.x` 映射到数据最内层（内存上连续）的那一维**。对行主序的二维数组，就是让 `threadIdx.x` 走列方向。

归约的情形稍有不同但同理。朴素的交错寻址（interleaved addressing）版本 `if (tid % (2*s) == 0) sdata[tid] += sdata[tid+s];` 既发散又访存不合并；改成顺序寻址（sequential addressing）`for (s = blockDim.x/2; s > 0; s >>= 1) if (tid < s) sdata[tid] += sdata[tid+s];` 后，活跃线程在下标上连续，访存完全合并，发散也消失了。两个版本算法完全一样。

### 数组结构与结构数组

数据布局的选择会放大或消除上面所有问题。对同一批记录，有两种经典布局：

```c
struct foo { float a; float b; float c; int d; } A[8];   // AoS：结构数组
struct foo { float a[8]; float b[8]; float c[8]; int d[8]; } A;  // SoA：数组结构
```

还有一种折中的 **ASTA**（array of structure of tiled array，把每个字段切成小块，`float a[4]; ... ` 再外套一层数组），它的好处是能更快地在 AoS 与 SoA 之间转换，而且便于原地（in-place）转换以省内存。

**CPU 偏好 AoS，GPU 偏好 SoA**，原因直接来自执行模型。CPU 上一个核心顺序处理一条条记录，一条记录的所有字段落在同一条缓存行上，AoS 的空间局部性最好。GPU 上一个线程束的 32 个通道同时处理 32 条记录的**同一个字段**，SoA 下这 32 个值在内存里相邻，一次合并访存搞定；AoS 下它们相隔一个结构的大小，退化成跨步访问。实测把结构大小（等价于跨步）从 1 扫到 1024，GPU 的吞吐随结构变大急剧下降，而 CPU 的下降要平缓得多，而且 CPU 多线程还能靠更多核心补偿。

实际工程里这件事往往需要在框架层做：深度学习框架的张量布局（NCHW 与 NHWC 之类）本质上就是 AoS/SoA 的高维推广。关于向量处理器为什么有同样的偏好，见「处理器微结构」一节的「SIMD 与向量处理器」；关于用形状、步长、布局代数系统化地描述这件事，见「算子与核函数优化」一节的「形状步长模型与布局代数」。

### 共享内存协作取数与分块

合并访存解决的是「同一次访问要不要浪费带宽」，分块（tiling）解决的是「同一份数据要不要被重复读」。

最小的例子是滑动窗口求和（等价于半径为 $R$ 的一维卷积）。朴素写法每个线程读 $2R+1$ 个元素：

```cuda
#define RADIUS 2
__global__ void WindowSumNaive(const float* A, float* B, int n) {
    int out = blockIdx.x * blockDim.x + threadIdx.x;
    if (out < n) {
        float sum = 0;
        for (int d = -RADIUS; d <= RADIUS; ++d) sum += A[out + d + RADIUS];
        B[out] = sum;
    }
}
```

一个 128 线程的块总共发出 $5 \times 128 = 640$ 次全局读，可是这些读里有大量重复——相邻线程的窗口重叠了 4 个元素。把块需要的那一段（128 个输出要用到 $128 + 2R = 132$ 个输入）一次搬进共享内存，重复就消失了：

```cuda
__global__ void WindowSumShared(const float* A, float* B, int n) {
    __shared__ float temp[THREADS_PER_BLOCK + 2 * RADIUS];
    int base = blockIdx.x * blockDim.x;
    int out  = base + threadIdx.x;
    if (out < n) temp[threadIdx.x] = A[base + threadIdx.x];          // 每人搬一个
    if (threadIdx.x < 2 * RADIUS && base + THREADS_PER_BLOCK + threadIdx.x < n)
        temp[threadIdx.x + THREADS_PER_BLOCK]                         // 前 2R 个线程
            = A[base + THREADS_PER_BLOCK + threadIdx.x];              // 顺手搬光环（halo）
    __syncthreads();
    if (out < n) {
        float sum = 0;
        for (int d = -RADIUS; d <= RADIUS; ++d) sum += temp[threadIdx.x + d + RADIUS];
        B[out] = sum;
    }
}
```

全局读从 640 次降到 132 次，接近 5 倍；而且这 132 次是完全合并的，而原来的 640 次里有一大半落在别人已经取过的缓存行上。两个要点：装载由**全块分工**完成（每个线程搬自己那份，再由少数线程补上两端的光环），以及装载与使用之间**必须有一个 `__syncthreads()`**。

同样的模式扩展到二维卷积（$3\times3$ 高斯滤波之类）就是把一块 $(L+2)\times(L+2)$ 的图像区域搬进共享内存，块内 $L\times L$ 个线程各算一个输出像素；每个输入像素被 9 个输出复用，装载量从 $9L^2$ 降到 $(L+2)^2$。

矩阵乘是这套思路收益最大的地方，也是最标准的三级分块（全局 → 共享 → 寄存器）。算一下访存量，令 $C = A \times B$，均为 $N \times N$：

| 方案 | 每个计算单元的全局读 | 单元数 | 全局访存总量 | 共享内存访存总量 |
| --- | --- | --- | --- | --- |
| 朴素：每线程算一个元素 | $2N$ | $N^2$ | $2N^3$ | — |
| 寄存器分块：每线程算 $V \times V$ | $2NV$ | $N^2/V^2$ | $2N^3/V$ | — |
| 共享内存分块：每块算 $L \times L$，每线程 $V\times V$ | $2LN$（每块） | $N^2/L^2$ | $2N^3/L$ | $2N^3/V$ |

所以分块把全局访存量按分块边长**成比例地**降下来：$L = 64$ 就是 64 倍。代码骨架是

```cuda
__global__ void mm(const float* A, const float* B, float* C) {
    __shared__ float sA[S][L], sB[S][L];
    float c[V][V] = {0};
    float a[V], b[V];
    for (int ko = 0; ko < N; ko += S) {
        __syncthreads();
        // 协作装载：sA ← A[ko:ko+S, yblock*L : yblock*L+L]，sB 同理
        cooperative_fetch(sA, A, ko, blockIdx.y * L);
        cooperative_fetch(sB, B, ko, blockIdx.x * L);
        __syncthreads();
        for (int ki = 0; ki < S; ++ki) {
            // 从共享内存取进寄存器片段，再做 V×V 外积累加
            load_frag(a, sA, ki, threadIdx.y * V);
            load_frag(b, sB, ki, threadIdx.x * V);
            for (int y = 0; y < V; ++y)
                for (int x = 0; x < V; ++x) c[y][x] += a[y] * b[x];
        }
    }
    store(C, c);
}
```

两个 `__syncthreads()` 都不能省，而且职责不同：装载之后那个保证「所有人都装完了才开始算」；循环开头那个保证「所有人都算完了才覆盖共享内存」。少了后者就是经典的写后读竞争——快的线程开始装下一块，慢的线程还在读上一块。

「协作装载」这一步在真实代码里要手写成循环，因为块里的线程数通常和分块的元素数不相等：

```cuda
int nthreads = blockDim.y * blockDim.x;
int tid = threadIdx.y * blockDim.x + threadIdx.x;
for (int j = 0; j < L * S / nthreads; ++j) {
    int y = (j * nthreads + tid) / L;
    int x = (j * nthreads + tid) % L;
    sA[y][x] = A[(ko + y) * N + yblock * L + x];
}
```

注意这里 `x = (...) % L` 让 `tid` 相邻的线程取相邻的列——装载本身也必须是合并的，否则省下的全局访存量会被糟糕的访存效率吃掉。

实测的收益：一个带共享内存分块的矩阵乘核函数在 2080Ti 上相对朴素的 CPU 实现有约 94 倍的端到端加速；在前面那个合并访存已经修好的核函数上再加分块，运行时间进一步降约 43%，内存吞吐到 410 GB/s、算力到约 6.6 TFLOPS。

分块之后的下一个瓶颈往往换了地方。剖析报告里会出现 `mio_throttle` 这类告警——线程束停在等待 MIO（memory input/output）指令队列不满，而 MIO 流水线正是处理共享内存指令（以及特殊函数、动态分支）的。也就是说，瓶颈从全局内存转移到了共享内存的访问次数上。对应的手段叫**线程粗化**（thread coarsening）：让一个线程负责多个输出元素，把多次窄的共享内存读合并成少数几次宽的读，用更多寄存器换更少的共享内存访问。上面表格里的 $V$ 就是粗化因子。再往下的手艺——怎么选 $L$、$S$、$V$，怎么用 `ldmatrix` 喂张量核心，怎么做尾声（epilogue）融合——属于「算子与核函数优化」一节的「GPU 上的分块矩阵乘」。

### 共享内存存储体冲突

共享内存不是一块平坦的 SRAM，它是**交错（banked）**组织的。现代 NVIDIA GPU 把它分成 32 个等大的**存储体**（bank），连续的 32 位字映射到连续的存储体：

$$\texttt{bank} = (\texttt{addr} / 4) \bmod 32$$

每个存储体每周期只能服务一个地址。所以理想情况是一个线程束的 32 个线程各访问一个不同的存储体，32 次访问一个周期全部完成——这是共享内存「约 20 周期延迟、带宽接近寄存器」的前提。如果多个线程访问**同一个存储体的不同地址**，硬件只能串行化，这就是**存储体冲突**（bank conflict）。$k$ 路冲突慢 $k$ 倍，最坏的 32 路冲突让共享内存的优势荡然无存。

三条判定规则要记牢：

1. **冲突只在线程束内（更准确地说，在一次访问的一个波前内）发生**，不同线程束之间不冲突。4 字节访问时一个线程束就是一个波前；8 字节访问时一个线程束被拆成两个波前（因为一次最多搬 128 字节 = 32 个存储体各 4 字节），于是通道 0 和通道 16 即使落在同一个存储体也不冲突。
2. **广播不算冲突**：多个线程读**同一个地址**时，硬件把那个字广播给所有通道。
3. 冲突由地址模式决定，和逻辑下标无关。

跨步访问的冲突度很好算。线程 $i$ 访问 `sdata[i * s]`（4 字节元素），则 `bank = (i*s) mod 32`，冲突度是 $\gcd(s, 32)$：

- $s = 1$：无冲突。
- $s = 2$：2 路冲突。例如 `__shared__ double d[32]; double x = d[BaseIndex + tid];` 就是这个情形（8 字节元素相当于 $s=2$）。
- $s = 8$：8 路冲突。
- $s = 32$：32 路冲突。

最后这种是实践中最常踩的：`__shared__ float tile[32][32];`，线程 $i$ 访问 `tile[i][0]`（按列访问），地址偏移是 $32i$ 个元素，`bank = (32i) mod 32 = 0`——32 个线程全部打在存储体 0 上，32 路冲突。矩阵转置、以及矩阵乘里「A 按行取、B 按列取」的那一步，都会制造这种访问模式；正因为分块矩阵乘里 A 和 B 的两次取数方向不同，**只要两者保持同一种布局，G→S 和 S→RF 两段里必有一段引起冲突**。

有两类解法。

**填充（padding）** 最简单：把 `tile[32][32]` 改成 `tile[32][33]`。现在列访问的地址偏移是 $33i$，而 33 与 32 互质，`bank = (33i) mod 32 = i`，线程 $i$ 恰好落在存储体 $i$ 上，冲突完全消除。代价是浪费了 $32 \times 4 = 128$ 字节容量，而且行首地址不再按 128 字节对齐——这会妨碍需要对齐的宽指令（如 `ldmatrix` 和 TMA 的异步拷贝）。

**索引交错（index swizzling）** 更精细：不改变逻辑形状，只重排物理地址，让目标访问模式在存储体上摊开。最常用的是 **XOR 交错**。以一个简化的 $8\times8$、8 个存储体的例子说明，原始行主序下

$$\texttt{bank} = \texttt{logical\_col}$$

于是选中第 3 列就是 8 路冲突。XOR 交错改成

$$\texttt{mapped\_col} = \texttt{logical\_col} \oplus \texttt{row}, \qquad \texttt{bank} = \texttt{mapped\_col}$$

同一个逻辑列在不同行里被映射到不同的存储体：读 `logical_col = 0` 时第 0 到 7 行分别落在存储体 0 到 7，八次访问可以并行。这个构造的直觉就是**拉丁方**——每行是 $0\ldots7$ 的一个置换，每列也是。NVIDIA PTX 里的 `SWIZZLE_128B` 就是它的工业版本：以 16 字节（128 位）为一个扇区（sector），一行八个扇区共 128 字节正好覆盖全部 32 个存储体，一个 swizzle 原子（atom）有八行、共 1024 字节，用行坐标去 XOR 扇区坐标。CUTLASS 之类的库把这种映射藏在迭代器里，程序员写逻辑下标，迭代器负责算交错后的物理地址。

交错相对填充的好处是不浪费容量、不破坏对齐，因此在需要配合张量核心指令布局的场景里是唯一选择；坏处是地址计算复杂、容易写错，而且只对特定的元素宽度、对齐和访问模式成立。张量核心本身的数据布局要求见小节 3。

### 原子操作与直方图私有化

直方图统计是「多个线程更新同一个地址」的原型：

```
for (每个像素 i) {
    p = I[i];
    bin = f(p);
    Histogram[bin]++;      // 需要原子加
}
```

GPU 上的直接写法是每个线程处理一个（或若干个）像素，对全局内存里的 `Histogram[bin]` 做 `atomicAdd`。这在随机数据上还算能跑，在**自然图像**上会非常慢。原因是自然图像有极强的局部相关性：相邻像素的值常常相同或相近，看一小块灰度值就能体会——

```
169 170 171 174 177 182 187 192
169 173 173 175 177 181 185 189
169 173 173 175 177 180 184 188
```

同一个线程束的 32 个线程处理相邻的 32 个像素，它们投票的 bin 大量重合，束内冲突度经常接近 32，更新被完全串行化。

标准解法是**私有化**（privatization）：每个线程块在**共享内存**里维护一份自己的子直方图，块内所有原子加都打在共享内存上（延迟低得多，而且冲突只在块内发生），块结束时再把子直方图归并到全局直方图里——每个 bin 一次原子加，总的全局原子操作数从「像素数」降到「块数 × bin 数」。

```cuda
__global__ void histo(const unsigned char* img, int n, unsigned int* global_histo) {
    __shared__ unsigned int sub[NBINS];
    for (int b = threadIdx.x; b < NBINS; b += blockDim.x) sub[b] = 0;
    __syncthreads();
    for (int i = blockIdx.x * blockDim.x + threadIdx.x; i < n; i += blockDim.x * gridDim.x)
        atomicAdd(&sub[img[i]], 1);
    __syncthreads();
    for (int b = threadIdx.x; b < NBINS; b += blockDim.x)
        atomicAdd(&global_histo[b], sub[b]);
}
```

私有化的代价是共享内存容量：每块一份子直方图意味着 `NBINS × 4` 字节，256 个 bin 是 1 KB，还能接受；几千个 bin 就会严重限制每个 SM 上能驻留的块数，从而压低占用率。更激进的变体（每个线程束一份、甚至每个线程一份副本）能把冲突度降到更低，但容量需求成倍上升，只在 bin 很少时可行。注意子直方图的共享内存需求和线程数无关，这和矩阵乘、卷积那种随分块尺寸变化的需求不同，在算占用率时要分开考虑。

一个一般性的教训：**能用归约就不要用原子**。如果每个线程的贡献可以先在束内/块内用共享内存（或洗牌指令）归约成少量部分结果，再用少量原子操作合并，几乎总比让所有线程直接竞争同一个地址好。归约与扫描的系统性讲法见「并发与并行编程」一节的「GPU 上的归约、扫描与排序」和「聚集散布与组合原语」。

## 性能剖析与高级核函数写法

GPU 的缓存层次有一条和 CPU 很不一样的性质：**它不维护缓存一致性**。每个 SM 有自己的 L1 数据缓存，这些 L1 之间互不一致，默认写直达（write-through）到共享的 L2；全局内存的原子操作**绕过 L1、在 L2 上完成**，因此原子操作总能看到最新值。`volatile` 限定符会让编译器生成绕过 L1 的访存指令（如 PTX 的 `ld.cg`）。两次核函数启动之间，驱动会清空 L1——否则会出现「SM 0 在第一次启动里读过 `x` 留在 L1，SM 1 在第一次启动里改了 `x`（新值在 L2），第二次启动 SM 0 读到旧值」这种错误。这解释了为什么 CUDA 把「块间无依赖 + 核函数边界当屏障」定为模型：没有一致性协议可以依赖。L2 本身也不均匀，Ampere 和 Hopper 的 L2 是分区的，近端与远端延迟不等，这让分块的遍历顺序成为一个可优化量（关于一致性协议本身，见「存储层次」一节的「一致性问题与监听协议」；也有研究工作走另一条路，让内存受限负载把部分核心切换成缓存模式，用寄存器堆存标签与数据、用布隆过滤器预测命中，在芯片上临时换出更多缓存容量）。剖析一个核函数的瓶颈有三种互补办法，精度递增：**算法分析**——数出算法需要的指令数与字节数，算出指令:字节比，和硬件的「平衡比」对照（例如某代卡 fp32 是 3.76:1，向量加法只有 1 指令:12 字节，远低于平衡比，必然受带宽限制），最不准，因为它漏算了控制流和地址计算指令（向量加法实际编译出 17 条指令）；**剖析器**——读 `instructions_issued`、`dram_reads/writes` 这类计数器，或者直接看报告里的 IPC 与实测 GB/s，与理论峰值比较，经验阈值是 70%，若两项都远低于峰值，问题就是没被掩盖的延迟（也就是线程束不够或在途字节不足）；**源码改造**——把核函数改出「只访存」和「只算术」两个版本分别计时，和完整版本对比，由三段时间的相对长短判断是受访存限制、受指令限制、还是重叠得不好而受延迟限制，这是最准的办法，但要小心两个坑：编译器会删掉对输出无贡献的代码（把存操作塞进一个永假且依赖待存值的条件里骗过它），以及删代码会改变寄存器用量从而改变占用率（事后用执行配置的第三个参数补一点共享内存把占用率调回去）。另一个常见病灶是**寄存器溢出**：每线程寄存器数超限（或被 `-maxrregcount`、`__launch_bounds__` 人为压低）时，多出来的值被放进局部内存，带来额外的访存流量和指令数；核函数里下标无法静态解析的数组也会被迫放进局部内存。溢出不一定是灾难——溢出的字节往往能被 L1 装住——但它会出现在剖析报告里，值得先看一眼。

诊断之后的几种高级写法，共同点都是**用显式的结构换取对调度和重叠的控制**。**常驻核函数 / 持久线程**（persistent kernel / persistent threads）不再「一个线程块算一个输出分块」，而是只启动固定数量的线程块（通常等于 SM 数，或 SM 数 × 每 SM 可驻留块数），每个块在一个循环里自己领取下一个分块：早期的写法是用全局内存里的一个计数器加 `atomicInc` 当工作队列，现代的写法是用一个分块调度器（tile scheduler）按公式算出下一个分块坐标。它解决三个问题：几千个块的启动开销、每个新块面对的冷 L2、以及需要跨迭代保持片上状态的算法（例如用原子实现块间同步的 BFS，把两个核函数合成一个、避免反复重启）。它的第二个收益来自**分块遍历顺序**：按列主序线性排列的分块顺序，连续处理的若干个输出分块需要读入很多不同的输入分块；把分块按 $G \times G$ 的小组重排（Triton 里就是 `GROUP_M` 参数，TIRX 里是 `ClusterPersistentScheduler2D` 的 `l2_group_size`），四个输出分块所需的输入从「16 块 A + 4 块 B」变成「8 块 A + 8 块 B」，总读入量下降、L2 命中率上升。代价是它**打破了 CUDA 的抽象**——程序显式依赖「所有块都能同时驻留」这个实现细节，在 SM 数不同的卡上必须重新配置，而且一旦块数估错就可能死锁。**共享内存多缓冲与软件流水**（multi-buffering / software pipelining）则是把搬运与计算在时间上错开：共享内存里开一个 `PIPE_DEPTH` 级的环形缓冲，循环开始前先预取前 `PIPE_DEPTH` 个分块，主循环里「等第 $k$ 级就绪 → 在它上面算 → 把刚腾空的那一级拿去装第 $k+\texttt{PIPE\_DEPTH}$ 块」，用 mbarrier（带相位的屏障）协调生产与消费，并注意两个相位变量的翻转速率不同（累加器屏障每轮都翻，而某一级的拷贝屏障只在环转回这一级时才翻）。两级就是双缓冲，加深到三四级能容忍更长的搬运延迟、把 TMA 引擎和张量核心都喂满，代价是共享内存用量按级数线性增长、从而压低占用率——这也是为什么现代高性能核函数常常**故意**在低占用率下运行，把重叠显式做在少数驻留块内部（相关手法见「算子与核函数优化」一节的「启动开销、流水与调优方法」与「张量指令与访存延迟隐藏」，异步拷贝与张量核心流水见小节 3）。最后，把这些技术落到一个完整的实践里：典型的课程项目会让人从零实现一套 GPU 张量后端，分成紧凑化与按下标赋值（`compact`/`setitem`，难点是写出能处理任意维数的「可变层数循环」，靠一个下标向量手工进位）、逐元素与标量运算、归约、矩阵乘四部分；因为核函数参数不能是主机侧的变长容器，形状与步长要打包成定长结构体传进去。另一类经典练习是并行渲染器，它要求同时保证每个像素更新的原子性和不同图元之间的绘制顺序——这两个要求放在一起，正好把本小节讲的原子操作、块间无序、以及「需要定序就拆核函数」全部串了起来。

## 参考来源

- Stanford CS149 *Parallel Computing*（2025 秋）Lecture 7: GPU Architecture & CUDA Programming；CMU 15-418/618 配套讲义 05-CUDA-programming、10_cachecoherence、CUDA recitation，以及 2018/2019 年习题课 "Identifying Performance Limiters" 与 "Local Memory and Register Spilling"（Paulius Micikevicius, NVIDIA）；并行渲染器作业说明
- CMU 15-442/15-642 *Machine Learning Systems*（2026 春）Lecture 6: GPU Architecture & CUDA Programming；Blackwell GEMM 核函数优化作业说明
- CMU 10-414/714 *Deep Learning Systems*（2026 秋）Lecture 12: GPU Acceleration、Lecture 13: Hardware Acceleration Implementation 及 hw3 作业说明
- ETH Zürich *Computer Architecture*（2025 秋）Lecture 30: GPU Programming（含 Collaborative Computing 部分）；（2017 秋）Lecture 14；ETH Zürich *Digital Design and Computer Architecture*（2026 春）Lecture 20b: GPU Programming
- FlagOS 开放课程《智能计算系统软硬件基础》课时 02「异构计算编程模型基础」、课时 08「内存层次结构优化」、课时 24「布局与内存规划」，国际班讲义 Module 01；FlagGems 最佳实践《GPU 架构与编程介绍》《高性能探索：从 Triton 算子到高性能通用算子 FlagGems》；天数智芯 BI-V150 实验指导（Module 01 与 Module 03）
- Hugging Face *The Ultra-Scale Playbook* 及其配套 HetSys Course Lecture 4: GPU Memory Hierarchy
- MLC *Modern GPU Programming*（2026）Background、Data Layout、GEMM with Async Copy、TMA、Performance 等章节与 TIRX 语言参考；MLC 《机器学习编译》GPU 加速章节
- UCSD CSE/DSC 291 *Deep Learning Systems*（2026 春）4.14、4.16 两讲
- MIT 6.5940 *TinyML and Efficient Deep Learning Computing*（2026 秋）Lecture 11: TinyEngine
- UC Berkeley *Scalable AI*（2026 春）Lecture 2: All About Performance；（2026 秋）Lecture 3 与 Triton 作业
- UC Berkeley CS61C（2020 秋）Lecture 39: GPU Guest Lecture
- 南京大学《操作系统：设计与实现》（2022 春 / 2026 春）异构加速器与设备驱动相关讲次
- 《AI 系统：原理与架构》（ZOMI 开源教程）GPU 架构与 CUDA 关系、SIMD & SIMT 与芯片架构、推理系统内存优化相关章节
