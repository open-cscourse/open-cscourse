# CUDA 编程与访存优化

## 本小节的位置

- 小节 1 讲硬件：SM、线程束、发散、带宽层次
- 本小节讲程序员这一侧：编程模型 + 通用访存技术
- 小节 3 讲张量核心与异步矩阵乘流水
- 单个算子（GEMM、attention）的调优见“算子与核函数优化”
- 线程束调度、占用率算法：交叉引用，不重复

## CUDA 是三层东西

- **编程模型**：线程层次、存储空间、同步原语、语言扩展
- **软件栈**：驱动 → 运行时 API → 数学库 → CUDA-X → 框架
- **工具链**：`nvcc`、`cuobjdump`、`cuda-gdb`、`nvprof` / Nsight

## 编译路径

- 一个 `.cu` 文件混写主机与设备代码
- `nvcc` 静态分离两者
- 设备部分 → PTX（虚拟指令集）→ SASS（机器码，可 JIT）
- `cuobjdump --dump-ptx / --dump-sass` 看反汇编

## 从操作系统看 GPU

- GPU 像“一台完整的计算机”
- 但代码和数据都由 CPU 送过去
- 数据搬运：DMA
- 命令提交：用户态驱动经 `ioctl` / `mmap`
- `cudaMalloc`、`cudaMemcpy`、核函数启动大多落在 `ioctl` 上

## 主机-设备程序的六步

1. 主机分配并初始化（`malloc`）
2. 设备分配（`cudaMalloc`）
3. 主机 → 设备（`cudaMemcpy ... HostToDevice`）
4. 启动核函数（`kernel<<<grid, block>>>`）
5. 设备 → 主机（`cudaMemcpy ... DeviceToHost`）
6. 回收（`cudaFree`）

## 向量加法：设备代码

```cuda
__global__ void VecAdd(const float* A, const float* B,
                       float* C, int n) {
    int i = blockIdx.x * blockDim.x + threadIdx.x;
    if (i < n) C[i] = A[i] + B[i];   // 越界保护
}
```

- `__global__`：主机调用、设备执行，返回类型必须 `void`
- 传入的指针必须指向设备内存

## 向量加法：主机代码

```cuda
cudaMalloc(&dA, bytes);
cudaMemcpy(dA, hA, bytes, cudaMemcpyHostToDevice);
int threads = 256;
int blocks  = (n + threads - 1) / threads;   // 向上取整
VecAdd<<<blocks, threads>>>(dA, dB, dC, n);
cudaMemcpy(hC, dC, bytes, cudaMemcpyDeviceToHost);
cudaFree(dA);
```

## 几个必须记住的语义

- `cudaMalloc` 返回**设备指针**，主机解引用即崩溃
- 执行配置全形式：`<<<grid, block, sharedBytes, stream>>>`
- **核函数启动是异步的**，立刻返回
- 同流后续操作会等它；显式等待用 `cudaDeviceSynchronize()`
- 核函数无返回值，错误靠 `cudaGetLastError()`

## 最大的性能陷阱

- 核函数快了 50 倍，端到端一点没快
- 原因：每次调用都经 PCIe 来回搬数据
- PCIe 5.0 ×16 单向 ~32 GB/s
- H100 → 自己的 HBM：3.35 TB/s（差百倍）
- 铁律：**数据上了显存就留在显存**

## 线程层次

| 层次 | 协作能力 | 硬件对应 |
| --- | --- | --- |
| 线程 | 私有寄存器 | SIMD 通道 |
| 线程束（32） | 锁步、洗牌 | 一次 SIMD 发射 |
| 线程块 | 共享内存 + 屏障 | 同一个 SM |
| 簇（Hopper） | 分布式共享内存 | 相邻若干 SM |
| 网格 | 只共享全局内存 | 整个 GPU |

## 线程束不在语言里，但在性能里

- `threadIdx` 里找不到 warp
- 但它是硬件调度单位，也是性能模型的单位
- 合并访存、存储体冲突：**全部以线程束为单位分析**
- 块内线程按 `x` 最快线性化，再按 32 切

## 全局线程编号：一维

$$i = \texttt{blockIdx.x} \times \texttt{blockDim.x} + \texttt{threadIdx.x}$$

- `blockDim.x = 4`、`gridDim.x = 8`
- `blockIdx.x = 4`、`threadIdx.x = 0` → $4\times4+0 = 16$
- 网格覆盖 $0 \ldots 31$

## 全局线程编号：二维

$$\texttt{row} = \texttt{blockIdx.y}\times\texttt{blockDim.y} + \texttt{threadIdx.y}$$
$$\texttt{col} = \texttt{blockIdx.x}\times\texttt{blockDim.x} + \texttt{threadIdx.x}$$

- 行主序展平：`Image[row][col]` → `Image[row * width + col]`
- 二维只是为了下标自然，硬件没有二维概念

## 二维网格的例子

```cuda
dim3 block(16, 16, 1);
dim3 grid((1920 + 15) / 16, (1080 + 15) / 16, 1);  // (120, 68)
```

- $68 \times 16 = 1088 > 1080$
- 必然有线程越界 → 守卫 `if (row < h && col < w)` 是必需的
- 网格线程数可以超过数据量，多出来的直接退出

## 块大小怎么选

- 必须是 32 的倍数，常见 128 / 256 / 512
- 太大：单块资源需求高，SM 装不下几个块
- 太小：块内协作余地小，启动与同步开销占比高
- **块数应明显多于 SM 数**：喂满 + 无空窗
- 占用率算法见小节 1

## CUDA 内存空间

| 空间 | 限定符 | 作用域 | 位置 |
| --- | --- | --- | --- |
| 寄存器 | 自动变量 | 线程 | 片上 |
| 局部内存 | 溢出/动态下标数组 | 线程 | 片外 |
| 共享内存 | `__shared__` | 块 | 片上 |
| 全局内存 | `__device__` / `cudaMalloc` | 网格+主机 | 片外 |
| 常量内存 | `__constant__` | 网格（只读） | 片外+专用缓存 |

## 容易误解的四点

- 自动变量进寄存器，一周期可达
- 核函数内数组是线程私有的；寄存器不可索引
- “局部内存”不是一种内存，是全局内存里的私有区
- 寄存器溢出就是这么发生的

## 共享内存的真正价值

- 不只是“快”（~20 周期 vs ~500 周期）
- 而是块内线程**通信**的唯一低延迟手段
- 和 L1 共用同一块片上 SRAM，容量可划分
- 静态：`__shared__ float t[32][32];`
- 动态：`extern __shared__ float s[];` + 执行配置第三参

## 主机内存也分两种

- **可分页内存**（`malloc`）：会被换出，DMA 不能直接用
- **固定内存**（`cudaMallocHost`）：不被换出，可直接 DMA
- 固定内存是 `cudaMemcpyAsync` 真并发的**前提**
- 代价：占物理内存，分配太多拖垮系统

## 存储层次（H100 级别）

| 层级 | 容量 | 延迟（周期） | 相对带宽 |
| --- | --- | --- | --- |
| 寄存器 | ~256 KB/SM | 1–2 | — |
| 共享/L1 | ~256 KB/SM | 20–30 | ~13 |
| L2 | ~50 MB | ~200 | ~3 |
| HBM | 80–96 GB | 200–1000 | 1（3.35 TB/s） |

## 存疑：周期数

- 一份资料：寄存器 1、共享 5、全局 500
- 另一份：共享 ~20、全局 400–800
- H100 级：共享 20–30、L2 ~200、HBM 200–1000
- 差异来自是否含地址计算、是否有竞争、代际差别
- **按量级判断**：$1 / 10^1 / 10^2 / 10^2{-}10^3$

## 延迟与带宽的关系

$$\text{有效带宽} \approx \frac{\text{在途字节数}}{\text{访存延迟}}$$

- 小里特尔法则在访存上的形态
- 要用满带宽，必须凑够同时在途的字节
- 这是“提高占用率”和“展开循环”共同的理论依据

## H800 实测（一）：并发不足

| 配置 | 在途 | 层级 | 延迟 | 估算 | 实测 |
| --- | --- | --- | --- | --- | --- |
| 1 块×128 | 512 B | L1 | 20.95 ns | 24.4 | 22.76 |
| 1 块×128 | 512 B | 全局 | 181.96 ns | 2.81 | 2.62 |

- 单位 GB/s
- **单个线程块只跑得出几 GB/s**，离峰值三个数量级

## H800 实测（二）：TLP 的效果

| 配置 | 在途 | 层级 | 延迟 | 估算 | 实测 |
| --- | --- | --- | --- | --- | --- |
| 132 块×128 | 66 KB | L1 | 25.92 ns | 2607 | 2428 |
| 132 块×128 | 66 KB | 全局 | 190.51 ns | 354 | 319 |
| 264 块×1024 | 1.03 MB | L1 | 189.6 ns | 5703 | 5309 |
| 264 块×1024 | 1.03 MB | 全局 | 445.14 ns | 2429 | 2251 |

## 从实测读出三条结论

- 并发几乎线性地提高带宽：2.6 → 2251 GB/s
- 占用率拉满后，再靠 ILP（展开、`float4`）推到 ~75% SOL
- 延迟随并发上升（182 → 445 ns），但带宽增长远盖过它
- 估算公式误差 7%–15%

## 一个随手算的估算

- 假设充分并行时全局访存延迟 ~400 ns
- 264 个块各读写连续 4 KB → 在途 $\approx 1.03$ MB
- $1.03\,\text{MB} / 400\,\text{ns} \approx 2.64$ TB/s ≈ HBM 峰值
- 这个 4 KB 正是半精度推理里单头一个 KV page 的量级

## 曲线上的两个拐点

- 块足迹 > L1 容量 → 流量外溢到 L2
- 数据总量 > L2 容量 → 外溢到 HBM，带宽台阶下降
- Ampere / Hopper 的 L2 **分区**：近端与远端延迟不等
- 这让分块遍历顺序成为可优化量

## 块内屏障 `__syncthreads()`

- 挂起直到块内所有线程到达
- 同时保证**内存可见性**：屏障前的写，屏障后可见
- 模式：协作装载 → 屏障 → 使用
- 漏掉它：`TILE ≤ 32` 时“碰巧”正确，数据一大就随机出错
- 放在发散分支里：行为未定义（通常挂死）

## 原子操作

- `atomicAdd/Sub/Exch/Min/Max/Inc/And/Or/Xor/CAS`
- 全局内存和共享内存都支持，返回旧值
- PTX：`atom.shared.add.u32`
- Tesla–Kepler：`LDSLK`/`IADD`/`STSCUL`/`BRA` 软件循环
- Maxwell 之后：原生 `ATOMS.ADD` 单指令

## 束内冲突度

- 定义：一个线程束里有多少线程更新同一地址（1–32）
- 冲突度 1：并发完成
- 冲突度 $k$：串行化，耗时 ≈ 基础 + $k$ × 冲突时间
- 降低手段：私有化（后面讲）

## 线程束级原语

- `__syncwarp()`：束内屏障
- `__shfl_sync()`：束内寄存器洗牌，不经共享内存
- `__ballot_sync()` / `__any_sync()` / `__all_sync()`：投票
- 归约、扫描、排序见“并发与并行编程”

## 为什么没有网格级屏障

- 核心假设：**线程块之间无依赖，可任意顺序执行**
- 这条假设换来**透明可伸缩性**：同一份二进制跑在任意 SM 数上
- 硬件不做：核心多时代价高
- 而且块数 > SM 数 × 每 SM 驻留块数时天然死锁

## 一段错的代码

```cuda
// 块 0                        // 块 1
/* 干活 */                    while (atomicAdd(&myFlag,0)==0) {}
atomicAdd(&myFlag, 1);        /* 干活 */
```

- 若只够驻留一个块，调度器先放块 1 → 死锁

## 互斥可以，定序不行

- 合法：`atomicAdd(&counts[A[i]], 1);`（直方图）
  - 原子性保证不丢计数，不要求任何块先于任何块
- 不合法：上一页的旗标
  - 它要求“块 0 先于块 1”

## 需要全局同步时：拆核函数

- 同流里前一个核函数全部结束，后一个才开始
- 核函数启动的硬软件开销都很低
- 并行归约：第一个核函数每块出一个部分和，第二个再归约
- 各级代码完全一样
- **这应当是默认选择**

## 主机侧同步的三级粒度

- `cudaDeviceSynchronize()`：等整个设备（最粗，毁掉重叠）
- `cudaStreamSynchronize(s)`：只等一个流
- 事件：`cudaEventRecord` / `Synchronize` / `ElapsedTime`
- `cudaStreamWaitEvent(s2, ev)`：跨流依赖

## 怎样正确计时

- 核函数启动异步 → 主机 `clock()` 量到的只是提交时间
- 正确：前后各记一个事件，读 `cudaEventElapsedTime`
- 或者主机计时前后都 `cudaDeviceSynchronize()`
- 必须先预热：首次启动含 JIT 与上下文初始化开销

## 流

- 流 = 一串按提交顺序执行的操作（OpenCL 叫命令队列）
- 同流严格有序，跨流无约束 → 可并发
- 不指定则进默认流
- 主要用途：让**传输与计算重叠**

## 重叠的三个条件

- 主机内存是**固定内存**
- 用 `cudaMemcpyAsync` 而非 `cudaMemcpy`
- 拷贝与核函数在**不同的流**里
- 硬件前提：拷贝引擎（DMA）与 SM 是独立单元，且双向独立

## 多流执行时间估算

$$T_n \approx \max(t_T,\, t_E) + \frac{\min(t_T,\, t_E)}{n}$$

- 核函数主导（$t_E \ge t_T$）：$t_E + t_T/n$
- 传输主导（$t_T > t_E$）：$t_T + t_E/n$
- 串行基线：$t_T + t_E$

## 算例：视频逐帧处理

- 6 帧，传输共 6 ms，计算共 12 ms
- 串行：18 ms
- 3 个流：$12 + 6/3 = 14$ ms（省 22%）
- 6 个流：$12 + 1 = 13$ ms，接近下界 12
- 再切下去收益递减、管理开销上升

## 流的代价

- 固定内存占物理内存
- 切太碎 → 每个核函数网格变小，SM 吃不饱
- 多流共用 SM 资源，互相挤占寄存器与共享内存
- 老的默认流与其他流有隐式同步，制造意外串行化
- 只用单方向时实测带宽常只有标称值一半

## 统一内存

```cuda
cudaMallocManaged(&data, bytes);   // 主机设备同一指针
memcpy(data, input, bytes);
gpu_kernel<<<blocks, threads>>>(data, ...);
cudaDeviceSynchronize();
```

- CUDA 6.0：UVA + 核函数边界整块迁移
- Pascal 起：GPU 页错误 → 真正按需迁移、显存超配

## 系统级原子

- CUDA 8.0 + Pascal/Volta：CPU-GPU 缓存一致性
- `atomicAdd_system(&h_out[x], inc)`
- OpenCL 2.0：`CL_MEM_SVM_FINE_GRAIN_BUFFER` + `CL_MEM_SVM_ATOMICS`
- HSA / C++AMP：普通 `malloc` + 平台原子

## CPU-GPU 协同的三种模式

- **数据划分**：同一任务按元素比例分给两边
- **粗粒度任务划分**：流水线不同阶段分给不同设备
- **细粒度任务划分**：同一数据结构上并发工作，靠系统原子协调

## 实测收益

| 案例 | 平台 | 相比纯 GPU |
| --- | --- | --- |
| 贝塞尔曲面（静态） | Jetson TX1 | +17% |
| 贝塞尔曲面 | AMD Kaveri | 最多 +47% |
| 矩阵原地补齐 | Jetson TX1 | +29% |
| 流压缩 | TX1 / Kaveri | +25% / 最多 +82% |
| BFS 动态选设备 | Jetson TX1 | ~+15% |

## 动态划分：自己领工作

```cuda
while (true) {
    if (threadIdx.x == 0)
        my_tile = atomicAdd_system(tile_num, 1);
    __syncthreads();
    if (my_tile >= number_of_tiles) break;
    /* 处理 my_tile */
}
```

- CPU 线程和 GPU 块抢同一个计数器 → 自动负载均衡
- 不需要事先猜比例

## BFS 为什么适合协同

- 前沿大小在迭代间变化极大
- 小前沿（纽约路网常只有几十到几百结点）填不满 GPU
- 此时在 CPU 上做更快
- 按前沿大小动态选设备 → 整体快约 15%

## 三条告诫

- **设备越多不一定越快**：CPU 线程会和 GPU 抢内存总线
- 缺页迁移有真实开销；极致性能仍倾向显式控制数据流向
- 显存超配会抖动：两边都慢，还要固定大量主机内存

## 同一个核函数的四种写法

```c
// CUDA
int i = blockDim.x * blockIdx.x + threadIdx.x;
// OpenCL
int gid = get_global_id(0);
// Metal
uint gid [[thread_position_in_grid]]
```

- 结构几乎相同，术语不同

## 术语对照

| 概念 | CUDA | OpenCL | AMD | Metal |
| --- | --- | --- | --- | --- |
| 网格 | grid | NDRange | grid | grid |
| 块 | block/CTA | work-group | workgroup | threadgroup |
| 线程 | thread | work-item | work-item | thread |
| 锁步组 | warp(32) | sub-group | wavefront(64) | SIMD group |
| 块内暂存 | shared | local | LDS | threadgroup |

## ROCm 与 MI300X

- ROCm（2016）：对标 CUDA 的开放栈，HIP API 近乎逐一映射
- 2020 年起架构线拆为 CDNA（计算）/ RDNA（图形）
- MI300X（2023）：每 XCD 物理 40 CU、启用 38 + 4 MB L2
- 8 个 XCD = 304 CU，对外呈现为单个 GPU
- 每 CU 4 个 SIMD；**wavefront 64 线程而非 32**

## 接口可移植 ≠ 性能可移植

- BI-V150（CoreX）：PyTorch 里照样写 `device="cuda:0"`
- 但：NVIDIA 二进制**不能直接运行**
- warp 大小 **64** → `threadsPerWarp=[16,4]`、`warpsPerCTA=[2,2]`
- CTA 线程数 = `num_warps × 64`
- NVIDIA 上调出的分块、`num_stages`、`num_warps` 不能搬

## 三件不同的事

- **API 兼容**：软件栈可以解决
- **源码可移植**：软件栈可以解决
- **性能可移植**：必须在目标硬件重新调优
- 自动调优（`@triton.autotune`）、统一栈（FlagGems / FlagTree）是抓手

## GPU 不是更快的 CPU

- Metal 现场演示：数组乘常数
- 小数组：CPU 明显更快（启动与传输的固定开销）
- 百万到上亿元素后 GPU 反超
- 最大缓冲区上（2018 年 Intel 集成 GPU）快近七倍
- 存在一个交叉点，这是所有 GPU 编程的前提

## DRAM 的物理性质

- 访问任一地址 → 一整段连续位置被并行读出，突发传回
- 内存控制器按固定粒度做总线事务
- 访问必须对齐，低位地址被屏蔽

## 一个线程读 4 字节

```
目标地址： 0x00001234
总线掩码： 0xFFFFFFE0     （屏蔽低 5 位）
实际事务： 0x00001220     （返回 32 字节）
```

- 只要 4 字节，**28 字节陪跑**
- 有效数据比例 $4/32 = 12.5\%$

## 合并访存

```cuda
int tmp = X[blockIdx.x * blockDim.x + threadIdx.x];
```

- 硬件拦下线程束的 32 个地址，同区间的合并成一次事务
- 连续 + 128 字节对齐 → 4 次 32 B 事务，效率 100%
- 不对齐 → 跨 5 个区间，效率 80%

## 跨步访问的代价

- 4 字节元素，线程 $i$ 访问 `A[i*s]`，一区间装 8 个元素

| $s$ | 区间数 | 效率 |
| --- | --- | --- |
| 1 | 4 | 100% |
| 2 | 8 | 50% |
| ≥ 8 | 32 | 12.5% |

- $s \ge 8$：取 1024 字节只用 128，按缓存行算损失可达 32 倍

## 矩阵乘朴素版的隐蔽陷阱

```cuda
const uint x = blockIdx.x * blockDim.x + threadIdx.x;
const uint y = blockIdx.y * blockDim.y + threadIdx.y;
for (int i = 0; i < K; ++i) tmp += A[x*K+i] * B[i*N+y];
```

- `(0,0)` 与 `(1,0)` 在同一线程束
- $i=0$ 时读 $A_{0,0}$ 与 $A_{1,0}$ — 相隔 $K$ 个元素
- `ncu` 直接报 uncoalesced

## 一行映射换十倍

```cuda
const int x = blockIdx.x * BLOCKSIZE + (threadIdx.x / BLOCKSIZE);
const int y = blockIdx.y * BLOCKSIZE + (threadIdx.x % BLOCKSIZE);
```

- 束内相邻线程共享 `x`（A 变广播）、`y` 不同（B 完全合并）
- 实测内存吞吐 ×10，执行时间降到约 1/10
- 口诀：**把 `threadIdx.x` 映射到内存最内层那一维**

## 归约的两个版本

```cuda
// 交错寻址：发散 + 访存不合并
if (tid % (2*s) == 0) sdata[tid] += sdata[tid+s];
// 顺序寻址：完全合并 + 无发散
for (s = blockDim.x/2; s > 0; s >>= 1)
    if (tid < s) sdata[tid] += sdata[tid+s];
```

- 算法完全一样，差别全在线程束的组织方式

## AoS 与 SoA

```c
struct foo { float a,b,c; int d; } A[8];              // AoS
struct foo { float a[8],b[8],c[8]; int d[8]; } A;     // SoA
```

- CPU 偏好 AoS：一条记录落在一条缓存行上
- GPU 偏好 SoA：一个线程束的 32 通道要同字段的 32 个相邻值
- ASTA 是折中，便于快速、原地互转

## 布局的实测曲线

- 把结构大小（= 跨步）从 1 扫到 1024
- GPU 吞吐随结构变大**急剧**下降
- CPU 下降平缓，且多线程可补偿
- 框架层的 NCHW / NHWC 本质上是同一回事

## 分块解决的是另一个问题

- 合并访存：同一次访问要不要浪费带宽
- 分块（tiling）：同一份数据要不要被重复读
- 载体：共享内存（程序员自己管的缓存）

## 滑动窗口求和：朴素版

```cuda
int out = blockIdx.x * blockDim.x + threadIdx.x;
float sum = 0;
for (int d = -RADIUS; d <= RADIUS; ++d)
    sum += A[out + d + RADIUS];
B[out] = sum;
```

- 128 线程的块共 $5 \times 128 = 640$ 次全局读
- 相邻线程的窗口重叠 4 个元素 → 大量重复

## 滑动窗口求和：协作装载版

```cuda
__shared__ float temp[THREADS_PER_BLOCK + 2 * RADIUS];
temp[threadIdx.x] = A[base + threadIdx.x];        // 每人搬一个
if (threadIdx.x < 2 * RADIUS)                      // 前 2R 个补光环
    temp[threadIdx.x + THREADS_PER_BLOCK]
        = A[base + THREADS_PER_BLOCK + threadIdx.x];
__syncthreads();
```

- 全局读 640 → 132，接近 5 倍，而且完全合并

## 矩阵乘三级分块的访存量

| 方案 | 全局访存总量 | 共享访存总量 |
| --- | --- | --- |
| 每线程算一个元素 | $2N^3$ | — |
| 寄存器分块 $V\times V$ | $2N^3/V$ | — |
| 共享分块 $L\times L$ | $2N^3/L$ | $2N^3/V$ |

- 分块把全局访存**按分块边长成比例**降下来
- $L=64$ 就是 64 倍

## 两个屏障，两种职责

```cuda
for (int ko = 0; ko < N; ko += S) {
    __syncthreads();          // 都算完了才覆盖共享内存
    cooperative_fetch(sA, sB, ko);
    __syncthreads();          // 都装完了才开始算
    for (int ki = 0; ki < S; ++ki) { /* V×V 外积累加 */ }
}
```

- 少了前一个 = 写后读竞争（快线程装下一块，慢线程还在读上一块）

## 协作装载要手写循环

```cuda
int nthreads = blockDim.y * blockDim.x;
int tid = threadIdx.y * blockDim.x + threadIdx.x;
for (int j = 0; j < L * S / nthreads; ++j) {
    int y = (j * nthreads + tid) / L;
    int x = (j * nthreads + tid) % L;
    sA[y][x] = A[(ko + y) * N + yblock * L + x];
}
```

- `% L` 让 `tid` 相邻的线程取相邻的列 — **装载本身也要合并**

## 分块的实测收益

- 共享内存分块矩阵乘：2080Ti 上端到端约 94× 于朴素 CPU
- 在已修好合并访存的核函数上再加分块：时间再降约 43%
- 内存吞吐 410 GB/s，算力约 6.6 TFLOPS

## 分块之后瓶颈换了地方

- 剖析报告出现 `mio_throttle`
- 线程束停在等 MIO 指令队列（共享内存、特殊函数、动态分支）
- 瓶颈从全局内存转到**共享内存访问次数**
- 对策：**线程粗化**，一个线程算多个输出，少次宽读代替多次窄读
- 粗化因子就是前面的 $V$

## 共享内存是分存储体的

$$\texttt{bank} = (\texttt{addr} / 4) \bmod 32$$

- 32 个等大存储体，连续 32 位字映射到连续存储体
- 每体每周期服务一个地址
- 理想：32 个线程各打一个体 → 一周期完成
- 多线程打同体不同址 → 串行化 = **存储体冲突**

## 三条判定规则

- 冲突只在**线程束内（一次访问的一个波前内）**发生
  - 4 字节访问：一束一波前
  - 8 字节访问：拆成两波前，通道 0 与 16 不互冲
- **广播不算冲突**（多线程读同一地址）
- 冲突由地址模式决定，与逻辑下标无关

## 冲突度 = $\gcd(s, 32)$

| 跨步 $s$ | 冲突度 | 例子 |
| --- | --- | --- |
| 1 | 无 | `sdata[tid]` |
| 2 | 2 路 | `__shared__ double d[32]; d[base+tid]` |
| 8 | 8 路 | — |
| 32 | 32 路 | `tile[32][32]` 按列访问 |

## 最常踩的那一个

```cuda
__shared__ float tile[32][32];
float x = tile[threadIdx.x][0];      // 按列访问
```

- 地址偏移 $32i$ → `bank = (32i) mod 32 = 0`
- 32 个线程全打存储体 0，**32 路冲突**
- 矩阵转置、矩阵乘里“A 按行、B 按列”都制造这种模式
- 两者同布局时，G→S 与 S→RF 必有一段冲突

## 解法一：填充

```cuda
__shared__ float tile[32][33];       // 每行多一个
```

- 偏移变 $33i$，33 与 32 互质
- `bank = (33i) mod 32 = i` → 完全无冲突
- 代价：浪费 128 字节；**行首不再 128 字节对齐**
- 会妨碍 `ldmatrix`、TMA 这类需要对齐的宽指令

## 解法二：XOR 索引交错

- 原始（8×8、8 体）：`bank = logical_col` → 选第 3 列 = 8 路冲突
- 交错后：

$$\texttt{mapped\_col} = \texttt{logical\_col} \oplus \texttt{row}$$

- 读 `logical_col = 0` 时第 0–7 行落在体 0–7，可并行
- 直觉就是**拉丁方**：每行每列都是一个置换

## 工业版：`SWIZZLE_128B`

- 以 16 字节（128 位）为一个扇区
- 一行 8 个扇区 = 128 字节，正好覆盖 32 个存储体
- 一个 swizzle 原子 8 行 = 1024 字节
- 用行坐标 XOR 扇区坐标
- CUTLASS 把映射藏在迭代器里：写逻辑下标，迭代器算物理地址

## 交错 vs 填充

| | 填充 | XOR 交错 |
| --- | --- | --- |
| 容量 | 浪费 | 不浪费 |
| 对齐 | 破坏 | 保持 |
| 实现 | 一行代码 | 地址计算复杂、易错 |
| 适用 | 通用 | 需配合张量核心布局时唯一选择 |

## 直方图：原子冲突的原型

```
for (每个像素 i) { bin = f(I[i]); Histogram[bin]++; }
```

- 自然图像局部相关性极强：
```
169 170 171 174 177 182
169 173 173 175 177 181
```
- 一束 32 个相邻像素投票的 bin 大量重合
- 冲突度常接近 32 → 完全串行化

## 私有化

```cuda
__shared__ unsigned int sub[NBINS];
for (int b = threadIdx.x; b < NBINS; b += blockDim.x) sub[b] = 0;
__syncthreads();
for (int i = gid; i < n; i += stride) atomicAdd(&sub[img[i]], 1);
__syncthreads();
for (int b = threadIdx.x; b < NBINS; b += blockDim.x)
    atomicAdd(&global_histo[b], sub[b]);
```

- 全局原子数：像素数 → 块数 × bin 数

## 私有化的代价

- 共享内存：`NBINS × 4` 字节/块（256 bin = 1 KB，还行）
- 几千个 bin 会严重压低占用率
- 每束一份、每线程一份：冲突更低但容量成倍上升
- 子直方图的需求**与线程数无关**（和矩阵乘不同）

## 一条一般性教训

- **能用归约就不要用原子**
- 先在束内/块内归约成少量部分结果
- 再用少量原子合并
- 几乎总优于让所有线程竞争同一地址

## GPU 缓存不维护一致性

- 每 SM 一个 L1，互不一致，默认写直达到 L2
- 全局原子**绕过 L1**，在 L2 上完成 → 总看到最新值
- `volatile` → 生成绕过 L1 的访存（如 PTX `ld.cg`）
- 驱动在核函数启动之间清空 L1
- 这解释了为什么模型要靠“块间无依赖 + 核函数边界当屏障”

## 剖析瓶颈的三种办法

- **算法分析**：指令:字节比 vs 硬件平衡比（如 3.76:1）
  - 向量加法 1:12 → 必然带宽受限；但漏算地址与控制流指令
- **剖析器**：IPC 与实测 GB/s 对比理论峰值，经验阈值 70%
  - 两项都远低 → 没被掩盖的延迟
- **源码改造**：只访存 / 只算术 / 完整三个版本对比计时（最准）

## 源码改造的两个坑

- 编译器会删掉对输出无贡献的代码
  - 把存操作塞进“永假且依赖待存值”的条件里骗过它
- 删代码会改变寄存器用量 → 改变占用率
  - 用执行配置第三参补共享内存把占用率调回去

## 寄存器溢出

- 超限（或被 `-maxrregcount`、`__launch_bounds__` 压低）→ 进局部内存
- 下标无法静态解析的数组也被迫进局部内存
- 代价：额外访存流量 + 额外指令
- 不一定是灾难（溢出字节常能被 L1 装住），但值得先看一眼

## 常驻核函数 / 持久线程

- 只启动固定数量的块（≈ SM 数），循环领取下一个分块
- 早期：全局计数器 + `atomicInc` 当工作队列
- 现代：分块调度器按公式算坐标
- 解决：启动开销、冷 L2、需要跨迭代保持片上状态的算法
- 代价：**打破 CUDA 抽象**，依赖“所有块同时驻留”，估错会死锁

## 分块遍历顺序

- 列主序线性排列：连续处理的输出块需要很多不同的输入块
- 按 $G\times G$ 小组重排（Triton 的 `GROUP_M`、`l2_group_size`）
- 四个输出块的输入：“16 块 A + 4 块 B”→“8 块 A + 8 块 B”
- 总读入量下降，L2 命中率上升

## 共享内存多缓冲与软件流水

- 共享内存开 `PIPE_DEPTH` 级环形缓冲
- 循环前预取前 `PIPE_DEPTH` 块
- 主循环：等第 $k$ 级 → 在它上面算 → 腾空的那级去装第 $k+\texttt{PIPE\_DEPTH}$ 块
- 用 mbarrier 带相位协调；两个相位变量翻转速率不同
- 两级 = 双缓冲；加深到三四级能容忍更长搬运延迟

## 为什么现代核函数故意压低占用率

- 多缓冲的共享内存用量按级数线性增长
- 占用率必然下降
- 但重叠被**显式**做在少数驻留块内部
- 这类核函数在低占用率下仍可接近峰值
- 依赖隐式重叠的简单核函数才需要高占用率

## CUDA 核函数实践

- 典型项目：从零实现 GPU 张量后端
  - 紧凑化与按下标赋值（难点：任意维数的“可变层数循环”）
  - 逐元素、归约、矩阵乘
- 核函数参数不能是变长容器 → 形状与步长打包成**定长结构体**
- 并行渲染器：同时要原子性 + 绘制顺序
  - 正好串起原子操作、块间无序、“要定序就拆核函数”

## 小结

- 编程模型：五步流程 + 三级线程层次 + 六种存储空间
- 性能的第一性原理：有效带宽 = 在途字节数 / 延迟
- 同步只有便宜的那几种；要全局同步就拆核函数
- 访存三件事：合并、分块、避存储体冲突
- 原子操作靠私有化降冲突度
- 接口可移植 ≠ 性能可移植
