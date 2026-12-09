# 加速器编程模型与软件栈

前两个小节讨论的是硬件：为什么要为深度学习造专用芯片，以及运算单元、片上存储、多核组织应该怎么设计。但是一块算力再高的加速器，如果没有一套能把算法映射到它上面去的语言、编译器、运行时和库，对用户来说就是一块无法使用的硅片。这个小节讨论的就是这一层：程序员看到的加速器长什么样（抽象硬件模型），用什么语言和什么执行模型去写它（异构编程模型与核函数），一份源码如何变成能在板卡上跑起来的可执行文件（分离编译与运行时），以及把一颗芯片变成一个可用平台所需要的全套软件（软件栈），最后讨论为什么这件事做起来比看上去难得多。

本小节以中科院计算所《智能计算系统》课程所用的抽象深度学习处理器（deep learning processor，DLP）模型和寒武纪 MLU 上的 Cambricon BANG C 语言作为主要实例。选它的理由不是它最流行，而是它的抽象层次被完整地公开讲授过：从五层硬件抽象一直到编译选项、调试器命令和算子库目录结构。读者在 CUDA、CANN/AscendCL、ROCm/HIP、SYCL 上看到的概念几乎一一对应，具体对应关系在各节里随时指出。写单个算子以及给算子调优属于 7.4 算子与核函数优化的范围，本小节只到语言原语和运行时接口为止。

## 抽象硬件模型与异构编程

### 为什么需要一层抽象硬件模型

加速器编程语言的所有设计都来自一个矛盾：硬件代际更新很快（核数、簇数、片上存储容量、支持的数据类型每一代都在变），而用户代码的生命周期很长。如果语言直接暴露物理资源，那么每换一代芯片程序就要重写；如果语言把硬件完全藏起来（像普通 C 那样只给一个平坦的内存和标量运算），那么用户根本没有办法表达"把这块数据搬到片上便笺存储器里再算"这种对性能起决定作用的决策。

解决办法是在二者之间插一层**抽象硬件模型**（abstract hardware model）：它保留对性能关键的结构（层次、并行度、存储层次、同步边界），但把每一层的具体数量和容量参数化，由内建变量和宏在运行时/编译时给出。程序只要按这个模型写，就可以在核数不同、簇数不同的同系列硬件上不改源码地运行。

### 五层抽象硬件模型

《智能计算系统》把一台多卡 DLP 服务器抽象成五个层次，从外到内是：

| 层次 | 名称 | 控制单元 | 存储单元 | 计算单元 |
|---|---|---|---|---|
| level 0 | 服务器级（server） | 若干 CPU | 主机端内存 | PCIe 互连的多块 DLP 板卡 |
| level 1 | 板卡级（card） | 板卡控制 | 板卡上的片外存储器 | 板上一颗或多颗（可经芯粒封装）DLP 芯片 |
| level 2 | 芯片级（chip） | 芯片控制 | 全片共享的高速缓存 | 多个处理器簇 |
| level 3 | 处理器簇级（cluster） | 簇控制 | 簇级共享存储器 | 簇内的若干处理器核 |
| level 4 | 处理器核级（core） | 取指译码发射 | 寄存器、神经元存储器、权值存储器 | 标量/向量/张量功能单元 |

这个模型有一个漂亮的递归性质：**每一层都由控制单元、存储单元和若干计算单元组成，而每个计算单元又是下一层的一个完整的"控制＋存储＋计算"三件套**，直到最底层的叶节点是真正执行基本运算的加速器核。递归结构带来两个直接后果。第一，系统算力的扩展方式是统一的：加核、加簇、加芯片、加板卡、加服务器，都是在某一层增加计算单元的个数，上层代码的组织方式不变。第二，同步和通信也呈层次结构：同一层的计算单元之间通过本层的存储单元共享数据，跨层数据交换必须显式搬移，这就决定了语言必须提供至少与层次数目相当的同步原语（见下文多核与多流同步机制）。

以寒武纪 MLU 为例，level 3/level 4 的具体形态是：每 4 个 MLU Core（文档中也叫 IPU）构成一个 Cluster；MLUv02 及之后的架构在每个 Cluster 内还额外放一个 Memory Core（也叫 MPU），以及一块被 Memory Core 和 4 个 MLU Core 共享的 SRAM。Memory Core 不能执行向量和张量指令，它只负责 SRAM 与片外 DDR、以及 SRAM 与各 MLU Core 之间的数据搬运——即它是层次结构里专门服务于 level 3 存储单元的搬运引擎。MLUv02 以前的产品没有 MPU，也没有 Cluster 这一级，这正说明"簇"这一层是为了给多核协作提供一块共享便笺而被引入的。

### 抽象存储模型

与五层硬件抽象配套的是一个层次化的存储模型。从服务器级往处理器核级走，**访问延迟递减、带宽递增、容量递减**——这是整个加速器编程的基本约束，也是几乎所有核函数优化的出发点。以 MLU 的命名为例：

| 名称 | 位置 | 作用域 | 用途 |
|---|---|---|---|
| GPR（general purpose register） | 核内 | 每个 MLU Core / Memory Core 私有 | 标量运算；向量指令的地址、长度、标量参数 |
| NRAM（neuron RAM） | 片上 | 每个 MLU Core 私有 | 向量/张量运算的输入输出、临时标量 |
| WRAM（weight RAM） | 片上 | 每个 MLU Core 私有 | 卷积核（权值）数据，有特殊布局要求 |
| SRAM（shared RAM） | 片上 | 一个 Cluster 内所有 MLU Core 与 Memory Core 共享 | 簇内多核共享中间结果、跨簇数据交互 |
| L2 Cache | 片上 | 全芯片共享 | 指令、Kernel 参数、只读数据；硬件保证一致性 |
| LDRAM（local DRAM） | 片外 | 每个 Core 私有，容量可配 | 片上放不下的私有数据 |
| GDRAM（global DRAM） | 片外 | 全部 Core 共享 | 主机与设备间传数据、任务间共享数据 |

注意 SRAM 的 S 是 Shared 而不是 Static，它是一块程序员可见的共享便笺，相当于 GPU 上的 shared memory；而 L2 Cache 才是由硬件管理、程序员透明的那一级。MLUv3 上这几块存储的典型容量是 NRAM 768 KB、WRAM 1024 KB、簇级 SRAM 4 MB、指令 Cache 64 KB，GPR 位宽 48 位——具体容量和设计权衡见本节小节 2（深度学习处理器的运算与存储设计），这里只需要记住它们在语言里都有对应的地址空间修饰符。

存储模型还决定了数据迁移和一致性规则，这是最容易写出错的地方：

- **隐式迁移**（implicit data movement）：标量数据借 GPR 完成。例如把一个 GDRAM 上的标量赋给 LDRAM 上的变量，编译器会自动插入两条访存指令，先 load 到 GPR 再 store 出去，用户不感知。
- **显式迁移**（explicit data movement）：向量和张量数据必须由用户调用搬移接口（如 `__memcpy`）完成，主机与设备之间的 DRAM 数据也必须由用户调用运行时拷贝接口完成。编译器不会替你把 GDRAM 上的张量自动搬到 NRAM 上。
- 一致性：NRAM/WRAM 在多核之间天然隔离，不存在跨核一致性问题，但**同一个核内部属于不同指令流的指令读写同一块 NRAM/WRAM 时必须由软件显式插入同步指令**；LDRAM 的读写在核内顺序执行、由硬件保证；SRAM 和 GDRAM 可被多个核并发读写，一致性要靠软件插同步；只有 L2 Cache 由硬件保证一致性。

这张一致性表是后面同步原语存在的理由：在这类架构上，"写完就能读到"只在极少数情形下成立。

### 智能编程语言的三大鸿沟

为什么不能直接用 C/C++ 或 Python 写加速器？课程把原因归纳成三条鸿沟，这是理解所有加速器语言设计取舍的最好框架。

**语义鸿沟（semantic gap）**：传统语言的核心语义层次太低。以卷积为例，用 C++ 的标量语义写一个完整的卷积要七重循环；用 Python/NumPy 的向量（array）语义可以降到四重循环；而如果语言本身就有张量（tensor）类型和卷积语义，一条语句就能表达整个运算。层次越低，用户要手写的索引计算越多，开发效率越低，编译器能看到的意图也越少——它看到的是一堆标量访存和乘加，而不是"这是一个卷积"，于是也就无法映射到张量运算单元。

**硬件鸿沟（hardware gap）**：智能计算硬件在控制、存储和计算三个方面都有传统语言无法描述的特性。存储上它用程序员可见的便笺存储器（scratchpad memory，SPM）而不是程序员透明的 Cache，于是"数据放在哪一级"成了程序里必须写出来的信息，而 C 语言的指针不带地址空间。计算上它提供面向智能计算的定制低位宽运算单元（FP16、BF16、INT8，甚至 INT4 和 Binary），而传统语言主要只有 INT 和 FP32 这些类型，写不出来也就用不上。这一条鸿沟的代价是可以量化的：在经典的矩阵乘实验里，仅从 Python/Java 换成 C 就有约 47 倍的性能提升，而如果进一步利用底层硬件提供的并行度、存储层次和向量指令，相对 Python/Java 的提升可达六万倍量级。换句话说，语言表达能力的缺失不是几个百分点的问题，而是几个数量级的问题。

**平台鸿沟（platform gap）**：它有两个层面。**功能可移植性**（functional portability）指用特定平台专用语言写的程序能不能在别的平台上正常跑——一段调用了 AVX intrinsic 的矩阵乘代码在 ARM 上根本编译不过，这就是功能不可移植。**性能可移植性**（performance portability）更难：在一个平台上精心调优过的程序，换到新一代硬件上还能不能保持高效率？由于加速器的核数、片上存储容量、对齐要求都在变，硬编码了这些参数的代码换代后往往性能大跌。理想的语言需要抽取不同硬件平台的共性特征，再在共性之上把性能关键特征作为语言特性提供给用户——这正是前面那层抽象硬件模型要做的事。

三条鸿沟合起来的结论是：领域专用编程语言（domain-specific language）是同时获得高开发效率、高性能和高可移植性的必经之路。各家的具体做法分两类：构建全新语言，或者对现有语言做异构并行扩展。对比几个代表：

| 语言 | 类别 | 主要编程考量 |
|---|---|---|
| OpenCL | 语言扩展 | 任务划分＋数据分布、通信、同步 |
| CUDA | 语言扩展 | 任务划分＋数据分布、通信、同步 |
| Copperhead | 新语言 | 以任务划分为主 |
| Merge | 新语言 | 以任务划分为主 |

实践中占绝对主流的是"对 C/C++ 做扩展"这一路：CUDA C、BANG C、AscendCL/Ascend C 都属于此类，因为它能复用用户已有的 C/C++ 知识和整条工具链。代价是语言里会出现一堆非标准的修饰符和内建函数。

### 异构编程模型：组成、编译器支持与运行时支持

异构计算系统由两类处理器组成：**通用处理器**作为控制设备（简称主机端，host），负责控制、调度、串行逻辑；**领域处理器**作为从设备（简称设备端，device），负责大规模并行计算或领域专用计算。二者通过 PCIe 之类的总线连接，协同完成一个完整任务。以 GPU、FPGA、TPU、DLP 为核心的系统都是这个结构的实例。GPU 侧的对应内容见 GPU 体系结构与编程/GPU 的由来与硬件组织。

异构编程模型要向用户提供的东西可以拆成两半。

**编译器支持**是异构并行编程模型的核心，它要解决四件事：

- *任务划分*：编程模型要给用户提供定义和划分并行任务的接口，编译器负责把这种划分落到并行架构上高效执行。
- *数据分布*：编译器和运行时需要根据算法与硬件架构特点选择合适的数据分布，以指导后续的编译和运行时优化。
- *数据通信*：设备端通常有多级存储空间，编译器必须支持各种地址空间声明，让用户能显式控制数据放在哪一级。
- *并行同步*：设备端程序要感知多核并行，编译器必须提供同步机制的支持。

**运行时支持**负责任务映射与调度，即决定任务具体在哪个设备、哪个计算单元、以何种顺序执行。分工是：控制部分和串行任务留在主机端执行，计算部分和并行任务下发到设备端执行。

在这个通用骨架之上，"智能编程模型"再补三样专门为深度学习准备的东西：Kernel 函数定义（设备端的核心计算任务）、编译器支持（把核心计算任务高效翻译成目标代码）、运行时支持（决定核心计算任务以何种方式映射到计算单元）。它和通用异构模型最大的区别是语言里直接内建了神经网络语义——提供 `__matmul`、`__mlp`、`__conv` 这类内建函数，分别对应矩阵乘、全连接、卷积等典型运算，由编译器翻译成底层张量指令。这是对语义鸿沟的直接回应。

### 分离编译、多架构打包与链接流程

异构程序整体采用**分离式编程**（separate compilation）：主机端代码和设备端代码分开编写、分别编译，最后链接成一个可执行程序。但"分开编译"不等于"分开写文件"——在 BANG C 里主机端和设备端源码可以放在同一个文件中（后缀 `.mlu`，头文件后缀与 C/C++ 一致），拆分由编译器前端自动完成。完整流程如下：

1. 混合源码 `foo.mlu` 被 `cncc` 前端 driver 拆成主机端源码和设备端源码两份。
2. 主机端源码交给 clang/LLVM 编译，优化后生成对应主机架构（x86_64、aarch64 等）的目标文件。
3. 设备端源码由 LLVM 生成面向加速器的汇编语言（MLU 上叫 MLISA），再经 `CNAS` 汇编器处理得到设备端目标文件。如果用户指定了多个架构，则对每个目标架构分别走一遍，得到多份 `.o`。
4. 多架构的设备端目标文件由设备端链接器链接成一个**胖二进制**（fatbin，MLU 上文件后缀 `.cnfatbin`），并包装成主机端链接器能识别的目标文件。
5. 主机端链接器把主机端目标文件、包装后的 fatbin 和运行时库链接成最终的可执行程序或动态库。

中间经过的表示依次是 `.ll`（LLVM IR）→ `.s`（汇编）→ `.o`（目标文件）→ fatbin。fatbin 的意义在于一份可执行文件可以同时携带多代硬件的二进制，运行时根据实际设备挑选对应的那一份，这是功能可移植性在工程上的实现方式；代价是二进制体积随支持的架构数线性增长。编译过程中编译器还要做寄存器分配、地址空间推断（address space inference）、全局指令调度等优化，其中地址空间推断是加速器编译器特有的——它要在用户没有写满修饰符的地方推断出指针指向哪一级存储。

常用编译选项（以 `cncc` 为例，其他加速器工具链选项名不同但分类几乎一致）：

| 选项 | 作用 |
|---|---|
| `-o <file>` | 指定输出文件名 |
| `--bang-mlu-arch=mtp_372` | 指定具体架构号；可重复出现以生成多架构 fatbin |
| `--bang-arch=compute_30` | 指定目标"计算能力"代号 |
| `--target=x86_64-linux-gnu` | 指定主机端目标架构 |
| `-O0/-O1/-O2/-O3/-Os` | 优化级别；不写时默认 `-O0`，即完全不做自动优化 |
| `-g` | 生成调试信息；目前只能与 `-O0` 配合 |
| `-c` / `-S` / `-E` | 只做到汇编/编译/预处理为止 |
| `--bang-device-only` / `--bang-host-only` | 只编译设备侧或只编译主机侧；前者常与 `-S` 配合输出 MLISA 汇编 |
| `-emit-llvm` | 与 `-S` 配合输出 LLVM IR |
| `--bang-stack-on-ldram` | 把栈放到 LDRAM 上（默认在 NRAM 上） |
| `-###` | 打印编译子命令行，用来看清整条异构混合编译流程 |

一次性混合编译与分步编译两种用法：

```sh
# 混合编译，直接得到可执行文件
cncc vecadd.mlu -o vecadd --bang-mlu-arch=mtp_372 -O3

# 分步编译：先把 .mlu 编成位置无关目标文件，再用主机编译器链接
cncc vecadd.mlu -o vecadd.o --bang-mlu-arch=mtp_372 -c -fPIC
g++ vecadd.o main.cpp -I /usr/local/neuware/include -L /usr/local/neuware/lib64 -lcnrt -o vecadd
```

分步编译是把算子打包成动态库、再被框架或算子库加载时的标准做法；注意最后一步链接的是运行时库（`-lcnrt`），这说明设备端代码的加载、Kernel 的启动都由运行时库在主机端完成。值得注意的是 `-O0` 是默认优化级别，这与主机编译器的习惯一致，但在加速器上后果更严重——不开优化的核函数常常慢上一个数量级。

### Kernel 定义、任务规模与任务调度类型

设备端执行的函数叫**核函数**（kernel）。在资源允许的情况下设备可以同时执行多个并行的 Kernel。语言层面的约定是：

- 每个 Kernel 有且仅有一个入口函数，用 `__dlp_entry__`（BANG C 里是 `__mlu_entry__` 或 `__mlu_global__`）修饰，返回值类型必须是 `void`。
- 设备端的普通函数用 `__dlp_device__`（BANG C 里是 `__mlu_func__`）修饰，只能被设备端其他函数调用，不能被主机端调用；反之 Kernel 只能由主机端调用，不支持设备端调用。

```c
__mlu_entry__ void MatMul(half *dC, const half *dA, const half *dB, int m, int n, int k);
__mlu_func__  void LoadTile(half *nram_dst, const half *gdram_src, int bytes);
```

主机端启动 Kernel 有两种等价写法：显式调用运行时接口，或者使用编译器与运行时配合实现的三尖括号语法糖（syntactic sugar）。

```c
ret = InvokeKernel((const void *)MatMul, dim, ktype, args, 0, queue);
// 等价于
MatMul<<<dim, ktype, queue>>>(dC, dA, dB, m, n, k);
```

启动一个 Kernel 必须指定两个相互独立的参数，初学者最容易把它们混在一起：

**任务规模**（task dimension）描述*任务怎么划分*。用户把一个完整计算拆成一系列可并行的任务（task），所有 task 构成一个三维网格，由 `dim3` 型变量给出 `dim.x/dim.y/dim.z`。核函数内部可用的内建变量是：

| 内建变量 | 含义 |
|---|---|
| `taskDimX/Y/Z` | 三个方向的任务规模，分别等于主机端指定的 `dim.x/y/z` |
| `taskDim` | 任务总规模，$taskDim = taskDimX \times taskDimY \times taskDimZ$ |
| `taskIdX/Y/Z` | 当前任务在三个方向上的编号 |
| `taskId` | 降维后的线性任务编号，$taskId = taskIdZ \times taskDimY \times taskDimX + taskIdY \times taskDimX + taskIdX$，取值 $[0, taskDim-1]$ |
| `coreDim` | 单个 Cluster 内的计算核个数（MLU370 上为 4） |
| `coreId` | 当前核在 Cluster 内的逻辑编号，取值 $[0, coreDim-1]$ |
| `clusterDim` | 本次 Kernel 调用所占用的 Cluster 个数（UNION4 时为 4） |
| `clusterId` | 当前 Cluster 的逻辑编号，取值 $[0, clusterDim-1]$ |

「存疑」关于 `clusterDim` 的定义，课程材料里有两种说法：多数处（实验手册与任务类型示例）说它等于本次 Kernel 启动所需的 Cluster 个数（即 UNIONn 的 n），另有一张表格写作"等于 Chip 内的 Cluster 个数"。从同一份材料内部的示例（Union2 时 `clusterDim = 2`）看，前者才是实际语义，本文按前者叙述。

`taskId` 是写并行核函数时最常用的变量：由于每个核上跑的是同一份代码，差异化处理全靠 `taskId` 等内建变量来索引自己该处理的那一块数据。这与 CUDA 里用 `blockIdx.x * blockDim.x + threadIdx.x` 算全局索引的套路是同一回事，区别只在于一个 task 对应一个核（粒度是向量/张量级），而 CUDA 的一个 thread 粒度是标量级——这个粒度差异是后面讨论 SIMT 与 DSA 差距的根源。

**任务调度类型**（task scheduling type / function type）描述*任务需要多少硬件资源*，即 Kernel 实际执行时会启动多少个物理核或簇：

- `BLOCK`：单核任务，按单核调度，至少占用一个核。不支持使用共享 SRAM，也不支持跨 Cluster 通信。
- `UNIONn`（n = 1, 2, 4, 8…，必须是 2 的正整数次幂）：多核并行任务，需要占用 n 个 Cluster。按一个 Cluster 含 4 个核算，UNION1 占 4 个核，UNION2 占 8 个核。

调度类型必须由用户在编程时指定，运行时只有当空闲硬件资源不少于调度单位时 Kernel 才会被调度。于是出现一个重要的解耦：**任务规模可以超过调度类型所对应的核数**。比如 `taskDim = 16` 而调度类型是 UNION2（一次占 8 个核），调度器就会把同一份 Kernel 程序在时间维度上执行两轮。这意味着 `taskDim` 是逻辑并行度，调度类型是物理并行度，二者的比值就是每个物理核要串行承担的任务批数。

举个配置任务规模的例子：要做长度 16384 的向量加法，若选 UNION2（2 个 Cluster、8 个核），则 `dim.x` 取 8 的倍数比较自然。取 `dim = {8, 8, 4}` 时 `taskDim = 256`，每个 task 处理 $16384 / 256 = 64$ 个元素；取 `dim = {8, 4, 2}` 时 `taskDim = 64`，每个 task 处理 256 个元素。每个 task 一次处理多少元素，直接决定了核函数里 NRAM 缓冲区要开多大，以及向量指令的长度能不能满足对齐要求——所以任务规模不是随便填的，它和片上存储容量是耦合的。

### 队列与任务映射时序

**队列**（queue，CUDA 中称 stream）是任务执行的环境。计算任务下发到队列中执行，同一个队列可以容纳多个任务。队列有三条性质，它们共同定义了异构程序的执行语义：

- **串行性**：下发到同一个队列中的任务，按下发顺序串行执行。
- **异步性**：任务下发到队列是异步过程，下发完成后控制流立即回到主机，主机程序继续往下执行。要等队列中所有任务完成，需显式调用队列同步接口（`QueueSync` / `cnrtQueueSync`）。
- **并行性**：不同队列中的任务并行执行。希望任务间并行，就创建多个队列并把任务分配到不同队列。

运行时（或硬件）不断把任务放进队列，一旦硬件计算资源有空闲，就从队列里取一个任务执行。把"调度类型决定资源需求"和"队列决定顺序约束"这两条规则放在一起，就能推演出异构程序的时序。设想一台只有 4 个 Cluster 的设备，主机端在同一个队列里依次异步发射三个无数据依赖的 Kernel：K1 是 UNION2，K2 是 UNION1，K3 是 UNION4。

- 三次发射都是异步的，主机不等待，所以三个 Kernel 几乎同时进入队列。
- 设备端调度器取出 K1，发现 4 个 Cluster 全空闲，立刻执行，K1 占住 2 个 Cluster。
- 调度器接着看到 K2，只需 1 个 Cluster，当前还剩 2 个，于是 K2 也几乎同时开始执行。此时共占 3 个 Cluster。
- 调度器再看 K3，它需要 4 个 Cluster，而现在只剩 1 个空闲，于是 K3 必须等待，一直等到 K1 和 K2 都结束、4 个 Cluster 全部空闲才能开始。
- 如果某个 Kernel 的 `taskDim` 超过了其调度类型所对应的核数，调度器还会把这同一份 Kernel 在时间序上重复执行若干轮。

这个例子说明三件事。第一，**调度类型越大，越容易被饿着**：一个 UNION4 任务要求四个 Cluster 同时空闲，在混合负载下可能长时间排不上，而若干个 UNION1 任务反而能把设备填满。第二，队列的串行性和调度的资源条件是两个独立的阻塞原因，诊断性能问题时要分清是"前面的任务还没做完"还是"资源凑不齐"。第三，主机端同步接口的调用位置是语义的一部分：用户可以在三次发射之间或之后的任意位置调用队列同步，放在三次发射之后意味着等队列中全部任务完成再继续执行主机端后续代码；放在中间就会把本可并行的发射串行化。

如果把 K1 和 K3 放在同一个队列、K2 放在另一个队列，则 K3 必须等 K1 完成（同队列串行），而 K2 可以与 K1 或 K3 并行——这就是用多队列表达并行与依赖的基本手法。更复杂的多流编排（h2d/compute/d2h 三条队列流水以隐藏 PCIe 传输时间）见 GPU 体系结构与编程/同步、流与跨平台编程，那里的 stream/event 模型与此处的 queue/notifier 模型是同构的。

## 核函数编程与运行时管理

这一节把上面的模型落到具体代码上：设备侧用什么语法写，主机侧用什么接口驱动，多核之间怎么同步，出了问题怎么查。

### BANG C 的语言要素

BANG C 是在 C/C++ 基础上增加了异构并行编程所必需的语法特性、计算原语、数据类型和内建变量，同时禁用了一些不适合异构环境的 C++ 特性（例如依赖运行时类型信息和异常的那些）。整个语言的扩展可以归成五类。

**函数修饰符**：`__mlu_entry__`（设备侧 Kernel 入口，只能由主机侧调用）、`__mlu_global__`（同为 Kernel 入口标记）、`__mlu_func__`（设备侧内联函数，只能被设备侧函数调用）。

**地址空间修饰符**（address space qualifier）用来描述设备侧变量位于哪一级存储，这是加速器语言相对 C 最本质的扩展：

| 修饰符 | 所在存储 | 可声明位置 | 初始化 |
|---|---|---|---|
| `__nram__` | NRAM，核私有 | 函数内或全局作用域 | 不自动初始化，需显式赋初值 |
| `__wram__` | WRAM，核私有 | 函数内或全局作用域 | 不支持初始化 |
| `__mlu_shared__` | SRAM，簇内共享 | 函数内或全局作用域 | 不支持初始化 |
| `__ldram__` | LDRAM，核私有片外 | 函数内或全局作用域 | 不自动初始化 |
| `__mlu_device__` | GDRAM，全局共享 | 函数内或全局作用域 | 不自动初始化 |
| `__mlu_const__` | GDRAM 上的常量，Kernel 启动时放置，所有 task 共享 | — | 不自动初始化 |

"不会被自动初始化"这一条是实际开发中极常见的 bug 来源：片上存储里是上一个 Kernel 留下的垃圾数据，而不是零。

**基础数据类型**：除 `int8_t`/`uint8_t`/`int16_t`/…/`int32_t`/`uint32_t`/`char`/`bool` 这些与 C 对应的类型外，关键的是低位宽浮点与定点类型：

| 类型 | 长度 | 说明 |
|---|---|---|
| `half` | 2 byte | 半精度浮点，IEEE-754 fp16 格式 |
| `float` | 4 byte | IEEE-754 fp32 |
| `bfloat16_t` | 2 byte | 脑浮点（brain floating point），1 位符号、8 位指数、7 位尾数；仅 MLUv03 及之后架构支持 |
| `int8` / `int16` | 1 / 2 byte | 定点类型，用于把浮点向量表示为定点向量，数值由尾数加指数（scale）共同表示 |

早期版本里 `float` 只支持类型转换计算而不参与张量运算，这一限制随硬件代际放开；而 `bfloat16_t` 的可用性直接取决于架构号——这是平台鸿沟在语言层面最直观的体现，也是 `__BANG_ARCH__` 这类宏存在的原因。

**宏与架构查询**：`__BANG_ARCH__` 用于在设备侧代码中区分架构，同一功能在不同架构上可能要走不同接口；`__MLU_NRAM_SIZE__`、`__MLU_SRAM_SIZE__`、`__MLU_WRAM_SIZE__` 分别给出当前架构的 NRAM/SRAM/WRAM 容量（单位 KB），可用来声明片上数组。注意用这些宏开数组时要给编译器留一些余量（编译器自身也要用片上空间放栈和临时变量），把容量开满会编译失败或运行时越界。这三个宏是实现"同一份源码跑在片上存储容量不同的硬件上"的关键机制：容量作为编译期常量参与切块计算，而不是写死数字。

**内建变量**：即上一节列出的 `coreId`、`coreDim`、`clusterId`、`clusterDim`、`taskId`、`taskDim*` 等，不需用户定义即可直接使用。

### 跨存储层次的数据搬移

由于层次化存储（典型地是一个 NUMA，non-uniform memory access 架构：不同核访问不同位置存储器的速度不同，对核 0 来说本板的 DDR0 是本地存储、另一侧的 DDR1 是全局存储），语言必须提供不同存储层次间的搬移操作。做法是定义一个统一的内建函数 `__memcpy`，用一个方向参数区分搬移类型：

```c
__memcpy(nram_src, gdram_src, bytes, GDRAM2NRAM);   // 片外 → 核私有片上
__memcpy(wram_w,   gdram_w,   bytes, GDRAM2WRAM);   // 片外 → 权值存储
__memcpy(sram_buf, gdram_src, bytes, GDRAM2SRAM);   // 片外 → 簇内共享
__memcpy(nram_buf, sram_buf,  bytes, SRAM2NRAM);    // 簇内共享 → 核私有
__memcpy(gdram_dst, nram_dst, bytes, NRAM2GDRAM);   // 算完写回
```

三种片上存储（NRAM/WRAM/SRAM）加两种设备内存（LDRAM/GDRAM）组合出十余种搬移方向，全都由方向枚举表达。还有两个维度的扩展需要知道：

- **同步与异步**：`__memcpy` 是同步搬移，`__memcpy_async` 发起异步搬移后立即返回，必须配合同步原语（如 `__sync_io`）才能确认数据到位。软件流水就建立在异步搬移之上。
- **多维搬移**：除连续的 1D 拷贝外还有 2D/3D 跨步（strided）拷贝，用 `src_stride`/`dst_stride` 描述。性能上的经验规则是：能用 1D 就不要用 2D/3D；必须用 2D/3D 时让最低维的切片尽量大。原因是跨步拷贝本质上是"1D 拷贝＋循环指令"，切片太小会让指令开销完全盖过搬移本身——实测中一个最低维长度为 1 的 2D 拷贝可以占到整个 Kernel 执行时间的 98% 以上。

### 计算语句：标量、向量与张量

标量计算有两种形式：运算符号（`+ - * /` 等）和内建函数（`abs`、`max`、`min` 等），由编译器映射到标量计算单元。标量计算吞吐远不及张量运算，但通用性和灵活性好，用来算地址、算循环边界、做控制流判断。

张量计算语句是智能编程语言的主要特点，通过内建函数直接映射到张量计算单元，并直接对精度类型和语义类型进行操作。一维（向量）层面的典型接口形如：

```c
__vector_add(DType *dst, const DType *lhs, const DType *rhs, int elem_num);
__vector_mul(DType *dst, const DType *lhs, const DType *rhs, int elem_num);
__vector_relu(DType *dst, const DType *src, int elem_num);
__vector_argmax(DType *dst, const DType *src, int elem_num);
```

BANG C 把 MLU 的数学类和神经网络类指令封装成库函数，统一以 `__bang_` 为前缀，声明在工具链头文件（`bang_math_decls.h`、`bang_device_functions_decls.h`）中。几类有代表性的接口：

| 接口 | 语义 |
|---|---|
| `__bang_add(half *dst, half *src0, half *src1, int32_t n)` | 两个向量对位相加 |
| `__bang_mul_scalar(half *dst, half *src0, half scale, int32_t n)` | 向量每个元素乘一个常数 |
| `__bang_cycle_add(half *dst, half *s0, half *s1, int32_t n0, int32_t n1)` | 把 `s0` 按 `n1` 分段，每段与 `s1` 做向量加（广播加法） |
| `__bang_transpose(half *dst, half *src, int32_t h, int32_t w)` | 把 `src[h][w]` 转置为 `dst[w][h]` |
| `__bang_matmul(dst, left_nram, right_wram, m, k, n, pos)` | 矩阵乘，要求左矩阵行优先在 NRAM、右矩阵列优先在 WRAM |
| `__bang_maxpool(half *dst, half *src, ic, ih, iw, kh, kw[, sx, sy])` | 最大池化；不给 stride 时以 `[kh, kw]` 为 stride |
| `__bang_maxpool_index(uint16_t *dst, …)` | 同上，但输出每次滑窗最大元素的下标而非值 |
| `__bang_max(half *dst, half *src, int32_t n)` | 求最大值；`dst` 的前半是最大值本身，后半是它在 `src` 中的下标 |
| `__bang_count(uint16_t *dst, half *src, int32_t n)` | 统计 `src` 中非零元素个数 |
| `__bang_select(half *dst, half *src0, half src1, int32_t n)` | 按掩码选元素；`dst` 第一部分是选出的元素个数，第二部分是元素集合 |
| `__bang_fusion(FUSION_FAM, dst, s0, s1, s2, n0, n1)` | 三个向量的乘加/乘减/加乘/减加等融合运算 |

这张表里有三个值得注意的语言设计模式。第一，**结果被打包在输出缓冲区的不同位置**（`__bang_max` 的值与下标、`__bang_select` 的计数与元素、`__bang_count` 的计数），这是因为张量单元一次写回一整块便笺，没有"返回标量"这种便宜操作，用户必须按约定的偏移去读，例如 `half maxNumber = dst[0]; uint16_t idx = ((uint16_t*)dst)[1];`。第二，**使用约束是接口的一部分**：张量计算通常要求源和目的都在 NRAM 上（权值在 WRAM 上），数据类型必须一致，长度最好满足计算单元的对齐要求（如 64 元素对齐）才能拿到最优性能；不满足约束时要么编译报错，要么性能大跌。第三，**融合接口的存在本身说明了瓶颈在哪**：把 `__bang_add` 后接 `__bang_mul` 换成一条 `__bang_fusion`，省掉的是一次 NRAM 中转和一条指令，这类改写属于算子优化范畴，见 7.4 算子与核函数优化。

### 从单核到多核：一个完整的向量加法

先看最简单的单核版本。设备侧：

```c
#include <bang.h>
#define LEN 1024

__mlu_entry__ void VecAdd(float *dst, const float *a, const float *b) {
  __nram__ float na[LEN];
  __nram__ float nb[LEN];
  __nram__ float nc[LEN];
  __memcpy(na, a, LEN * sizeof(float), GDRAM2NRAM);
  __memcpy(nb, b, LEN * sizeof(float), GDRAM2NRAM);
  __bang_add(nc, na, nb, LEN);
  __memcpy(dst, nc, LEN * sizeof(float), NRAM2GDRAM);
}
```

三步结构（搬入、计算、搬出）是几乎所有核函数的骨架，原因就是前面说的约束：张量指令只能吃 NRAM 上的数据。主机端用 `dim = {1,1,1}`、`ktype = BLOCK` 启动它。

改成多核时，核函数本身几乎不用变，只需用 `taskId` 把数据切开：

```c
#define PER_TASK 64

__mlu_entry__ void VecAddMC(float *dst, const float *a, const float *b) {
  __nram__ float na[PER_TASK], nb[PER_TASK], nc[PER_TASK];
  const int off = PER_TASK * taskId;        // 每个 task 处理自己那一段
  __memcpy(na, a + off, PER_TASK * sizeof(float), GDRAM2NRAM);
  __memcpy(nb, b + off, PER_TASK * sizeof(float), GDRAM2NRAM);
  __bang_add(nc, na, nb, PER_TASK);
  __memcpy(dst + off, nc, PER_TASK * sizeof(float), NRAM2GDRAM);
}
```

主机端把 `dim` 改成能覆盖全部数据的规模、把 `ktype` 改成 `UNION1` 之类即可。这里有两个实践要点。一是**余数处理**：如果总长度不能被 `taskDim` 与循环次数整除，必须加分支处理尾部，并且尾部的向量长度通常还要按对齐要求向上取整（例如把 `rem` 对齐到 64 的倍数再调用向量指令，而搬移时仍只搬 `rem` 个元素）。二是**片上容量约束**：NRAM 装不下一个 task 的全部数据时，要在核函数里再套一层循环做切块，块大小一般写成 `FLOOR_ALIGN(MAX_NRAM_SIZE / 份数, 对齐字节)` 这样由宏推导的形式，而不是常数——这样换硬件时不用改代码。

典型的"每 task 切块＋尾部处理"骨架是这样的（以逐元素激活函数为例）：

```c
const int limit = FLOOR_ALIGN(MAX_NRAM_SIZE / 2, 64) / sizeof(T);
int per_core = N / taskDim;
int repeat   = per_core / limit;
int rem      = per_core % limit;
for (int i = 0; i < repeat; i++) {
  __memcpy_async(nram_in, in + taskId * per_core + i * limit, limit * sizeof(T), GDRAM2NRAM);
  __sync_io();
  __bang_active_sigmoid(nram_out, nram_in, limit);
  __sync_compute();
  __memcpy_async(out + taskId * per_core + i * limit, nram_out, limit * sizeof(T), NRAM2GDRAM);
  __sync_io();
}
if (rem > 0) { /* 同上，长度换成 rem，向量调用长度用 CEIL_ALIGN(rem, 64) */ }
```

把 `__memcpy_async` 和 `__sync_io`/`__sync_compute` 按不同顺序重排，就能把搬入、计算、搬出三段错开成软件流水；再加一级簇内 SRAM 就成为五级流水。这些重排是算子调优的主要手段，属于 7.4 算子与核函数优化的内容，这里只说明语言为它提供的原语是异步搬移加分流同步。

### 运行时：设备、队列与内存管理

主机端代码的结构在所有异构平台上几乎相同。抽象接口与 MLU 上的 CNRT（Cambricon Runtime）接口对照如下：

| 类别 | 抽象接口 | CNRT 接口 | 说明 |
|---|---|---|---|
| 设备管理 | `GetDevice(int*)` / `SetDevice(int)` | `cnrtGetDeviceCount` / `cnrtGetDevice` / `cnrtSetDevice` | 查询数量、获取/设置当前线程上下文使用的设备序号 |
| 设备属性 | `DeviceGetAttribute(int*, attr, dev)` | `cnrtDeviceGetAttribute` | 查询核数、片上存储容量等 |
| 初始化 | `Init` / `Destroy` | — | 可由运行时库隐式自动完成，用户无需感知 |
| 队列管理 | `QueueCreate` / `QueueSync` / `QueueDestroy` | `cnrtQueueCreate` / `cnrtQueueSync` / `cnrtQueueDestroy` | 默认异步；Sync 阻塞直到队列中全部任务完成 |
| 设备内存 | `devMalloc` / `devFree` | `cnrtMalloc` / `cnrtFree` | 分配/释放设备内存 |
| 主机内存 | `hostMalloc` / `hostFree` | — | 分配可供高效传输的主机内存（页锁定） |
| 数据拷贝 | `Memcpy(dst, src, bytes, dir)` | `cnrtMemcpy(..., CNRT_MEM_TRANS_DIR_HOST2DEV / DEV2HOST)` | 方向由枚举给出 |
| Kernel 启动 | `InvokeKernel` / `<<<>>>` | `cnrtInvokeKernel` / `<<<dim, ktype, queue>>>` | 在主机端异步执行，返回错误码 |
| 计时 | Notifier 接口 | `cnrtNotifierCreate` / `cnrtPlaceNotifier` / `cnrtNotifierDuration` | 轻量任务，入队列按 FIFO 执行 |

一个完整的主机端流程是固定的九步，可以当作模板记下来：

1. 查询并选择设备（`cnrtGetDeviceCount`、`cnrtSetDevice`）；初始化与销毁由运行时库隐式完成。
2. 创建任务队列（`cnrtQueueCreate`），默认异步。
3. 设置任务规模（`cnrtDim3_t dim = {…}`）。
4. 设置任务调度类型（`cnrtFunctionType_t ktype = CNRT_FUNC_TYPE_BLOCK` 或 `..._UNION1`）。
5. 主机端准备输入、为输出分配空间；调用 `cnrtMalloc` 分配设备内存；用 `cnrtMemcpy` 把输入拷到设备。
6. 用 `<<<dim, ktype, queue>>>` 向队列添加 Kernel（异步返回）。
7. 调用 `cnrtQueueSync(queue)` 等待队列执行完成。
8. 用 `cnrtMemcpy` 把结果拷回主机并校验。
9. 释放资源：队列、设备内存、主机内存。

```c
cnrtSetDevice(0);
cnrtQueue_t q;  cnrtQueueCreate(&q);
cnrtDim3_t dim = {1, 1, 1};
cnrtFunctionType_t ktype = CNRT_FUNC_TYPE_BLOCK;

float *d_a, *d_b, *d_c;
cnrtMalloc((void **)&d_a, bytes);
cnrtMalloc((void **)&d_b, bytes);
cnrtMalloc((void **)&d_c, bytes);
cnrtMemcpy(d_a, h_a, bytes, CNRT_MEM_TRANS_DIR_HOST2DEV);
cnrtMemcpy(d_b, h_b, bytes, CNRT_MEM_TRANS_DIR_HOST2DEV);

VecAdd<<<dim, ktype, q>>>(d_c, d_a, d_b);
cnrtQueueSync(q);

cnrtMemcpy(h_c, d_c, bytes, CNRT_MEM_TRANS_DIR_DEV2HOST);
cnrtFree(d_a); cnrtFree(d_b); cnrtFree(d_c);
cnrtQueueDestroy(q);
```

与 CUDA 的对应关系是逐项的：`cnrtSetDevice`↔`cudaSetDevice`、队列↔stream、`cnrtMalloc`↔`cudaMalloc`、`cnrtMemcpy` 的方向枚举↔`cudaMemcpyHostToDevice`、Notifier↔event、`<<<dim, ktype, queue>>>`↔`<<<grid, block, shmem, stream>>>`。BANG C 在这一层明确参考了 CUDA Runtime 的主从交互方式；详见 GPU 体系结构与编程/CUDA 编程模型与存储层次。一个有实质差别的地方是三尖括号的第二个参数：CUDA 给的是线程块大小（纯粹的逻辑划分），而这里给的是任务调度类型（物理资源需求）。

计时用 Notifier：它是一种轻量级任务，不像计算任务那样占用计算资源，而是通过驱动从硬件读取运行参数，开销几乎可以忽略。把它像计算任务一样放入队列，按 FIFO 调度，于是夹在 Kernel 前后的两个 Notifier 之差就是 Kernel 的硬件执行时间。

```c
cnrtNotifier_t st, et;
cnrtNotifierCreate(&st);  cnrtNotifierCreate(&et);
cnrtPlaceNotifier(st, q);
Kernel<<<dim, ktype, q>>>(...);
cnrtPlaceNotifier(et, q);
cnrtQueueSync(q);
float latency;
cnrtNotifierDuration(st, et, &latency);
```

注意不同接口的时间单位不同（`cnrtNotifierDuration` 返回微秒，`cnrtNotifierElapsedTime` 返回毫秒），混用是常见的量级错误来源。设备侧也可以直接调 `gettimeofday` 统计代码片段耗时，但要记住主机端测到的 Kernel 墙上时间包含了发射和同步开销，与硬件执行时间不是一回事。

### 多核与多流同步机制

同步是这一小节里最需要想清楚的部分，因为加速器上存在**两个正交的并行维度**，它们各自需要一套同步原语。

**维度一：核内的指令流并行。** 一个核内有多条可并行执行的指令流水线。从编程模型角度看是四条流：IO 流（片外与片上之间的搬移）、Move 流（片上各级存储之间的搬移与类型转换）、Compute 流（向量与张量计算）、Scalar 流（标量算术逻辑）。位于不同流水线的指令可以并行执行，这就是核内的指令级并行，也是软件流水能够隐藏访存延迟的物理基础。相应地，核内同步原语按流划分：

- `__sync_io()`：等待 IO 流完成。
- `__sync_move()`：等待 Move 流完成。
- `__sync_compute()`：等待 Compute 流完成。
- `__sync_io_move_compute()`：等待这三条流全部完成，常用在软件流水的循环末尾。
- `__sync()`：同步一个核内所有指令队列，只有所有队列的指令都执行完毕才继续执行后续指令。

「存疑」关于指令流水线的条数与命名，课程材料里有两种描述：编程模型视角是 IO/Move/Compute/Scalar 四条流；硬件实现视角（MLUv3 的 MLU Core）描述为三类可并行的指令队列 XFU-PIPE（向量与张量）、DMA-PIPE（含 Move-DMA 与 IO-DMA 两个流）、ALU-PIPE（标量）。两者可以对上（DMA-PIPE 的两个流对应 IO 流与 Move 流），但具体分组随硬件代际变化，编程时应以该架构的语言手册为准。

**维度二：核间并行。** 对应抽象硬件模型的层次，至少需要三级：

| 原语 | 同步范围 | 说明 |
|---|---|---|
| `__sync` | 一个 Core 内的所有指令队列 | 核内同步，不涉及其他核 |
| `__sync_cluster` | 一个 Cluster 内的所有核 | 簇内所有核都到达同步点才继续 |
| `__sync_all` | 任务执行的所有核 | 参与同步的核数由任务调度类型决定：UNION1 时 4 个核参与，UNION2 时 8 个核参与 |

还有按核类型细分的变体：`__sync_all_ipu`（只同步计算核）、`__sync_all_mpu`（只同步 Memory Core）。

这里有一个与 CUDA 的重要区别值得专门指出：**CUDA 中同一个线程块内的 thread 可以同步（`__syncthreads`），而线程块之间的 thread 无法同步**；而这类 DLP 架构提供了 `__sync_all`，可以同步一次 Kernel 启动所涉及的全部核。代价是 `__sync_all` 的参与者由调度类型静态决定，不像 CUDA 的线程块那样可以超发并由硬件在时间上复用。同步原语的层次结构、以及"同步范围越大越贵"这条基本权衡，与一般并行编程中的屏障（barrier）完全一致，可参照并发与并行编程/可扩展锁与屏障。

实践上的核心原则是**控制同步范围：让尽可能少的核参与同步**。一次 `__sync_all` 要等最慢的那个核，在负载不均衡时代价极高；如果数据依赖只发生在簇内，就用 `__sync_cluster`；如果只是同一个核内两条流之间的依赖，就用 `__sync_io` 之类的分流同步，而不是一刀切的 `__sync`。另一个常见陷阱是忘记同步：由于 NRAM/SRAM/GDRAM 的一致性都要靠软件保证（见前面的一致性表），异步搬移发出后不同步就读，拿到的是旧数据，而且这种错误往往是间歇性的、随规模和时序变化的，极难复现。还要留意同步语句本身会约束指令重排，把同步点放在循环里不该放的位置，会直接让软件流水退化成串行。

一个容易被忽略的细节是：同步语句会把它之前的所有核都卡住，所以写在 `if (coreId == 0) {…}` 之外还是之内，语义完全不同——放在分支内部会导致只有一部分核到达同步点而死锁。正确的写法是让所有核都执行同步语句，用分支只包住真正需要差异化的计算。

### 异构程序调试

异构程序的调试困难来自三点：错误可能发生在主机端也可能在设备端；设备端有多个核在跑同一份代码；设备端的内存不能直接被主机端的调试器读。软件栈的回应是三层工具。

**语言级断言与输出**。最轻量的手段：

- `__assert(bool flag)`：条件为假时中止 Kernel。
- `__abort()`：以错误码 −1 退出 Kernel。
- `exit(int status)`：以指定状态码退出 Kernel。
- `printf("<格式化字符串>", <参数>)`：在设备侧代码中格式化输出，结果默认打印到控制台。格式与 C 语言大体兼容，形如 `%[标志][宽度][.精度][长度]类型`，并新增了 `%hf` 之类用于半精度的格式字符。

设备侧 `printf` 的实用价值很高，但要当心两点：多核同时打印会交错，通常要用 `if (taskId == 0)` 或把 `taskId` 打进格式串里；大量打印会严重改变时序，可能掩盖或制造竞争问题。

**专用调试器**。MLU 上是 CNGDB，基于 GNU GDB 二次开发（其他平台的对应物是 `cuda-gdb`、`msdebug` 等）。它全面兼容 GDB 原生命令，并增加了异构与多核支持：能在一次运行中同时调试设备端 BANG C 代码和主机端 C/C++ 代码，支持单核和多核应用，允许设置硬件断点、单步、以及检查和修改当前所在核上的变量与内存。

调试前准备有两步，缺一不可：编译时加 `-g` 并选 `-O0` 优化级别生成含调试信息的二进制；必要时配置被调试的目标设备号。使用流程：

```
$ cncc kernel.mlu -o kernel.o --bang-mlu-arch=mtp_372 -g -O0
$ g++ kernel.o main.cpp -o app -lcnrt -I${MLU_INC} -L${MLU_LIB}
$ cngdb app                 # 需要额外参数时用 cngdb --args app arg1 arg2
(cn-gdb) break kernel.mlu:45        # 按文件行号下断点
(cn-gdb) break SplitMiddle          # 按函数名下断点
(cn-gdb) break void kernel<int>(int*):37   # 模板实例也能下断点
(cn-gdb) run
(cn-gdb) print a                    # 打印变量
(cn-gdb) print taskId               # 内建变量即使程序里没用过也能打印
(cn-gdb) x/2wd 0x2333               # 按地址查看内存
(cn-gdb) info registers             # 查看寄存器
(cn-gdb) backtrace                  # 查看调用栈
(cn-gdb) step / next / continue     # 单步进入 / 单步跳过 / 继续
```

多核调试的关键是**调试焦点**（focus）概念。因为所有核跑同一份代码，调试器必须明确当前命令作用于哪个核；单步只对当前 focus 的核有效。查看与切换焦点：

```
(cn-gdb) cngdb info
 device cluster core pc  core state           focus
    0      0      0  85  KERNEL_BREAKPOINT      *
    0      0      1   0  KERNEL_BREAKPOINT
    0      0      2   0  KERNEL_BREAKPOINT
(cn-gdb) cngdb focus cluster 0 core 2
```

典型的并行调试场景是：把一个 UNION1 任务跑在 4 个核上，在核函数里用 `taskId` 索引各自的输出位置，然后用 `break` 加条件断点（`break file:line if taskId == 3`）停在可疑的核上，用 `cngdb info` 确认各核状态，用 `cngdb focus` 切过去用 `print` 看它私有 NRAM 里的数据。串行递归程序（如快速排序）的调试则更接近普通 GDB 的用法：`break` 在递归函数入口、`backtrace` 看递归深度、`display` 加单步观察变量变化、`up` 返回上一级调用栈再打印 NRAM 地址空间的变量。程序挂起或陷入死循环时用 Ctrl+C 手动中断——在多核加速器上，死锁最常见的原因正是上一节说的分支内同步。

**集成开发环境与剖析工具**。CNToolkit 是编译、调试、分析、运行的工具集，其中 CNStudio 是 VS Code 插件，提供语法高亮、自动补全和程序调试。性能剖析由 CNPerf 承担：`cnperf-cli record` 记录运行数据，`cnperf-cli kernel` 输出核函数的硬件性能计数器（PMU）数据（片外访存量与带宽、向量功能单元执行时间与利用率等），`cnperf-cli report` 输出主机端/设备端函数耗时与内存拷贝量汇总，`cnperf-cli timechart` 生成可在 `chrome://tracing` 里打开的时间线 JSON，用来看主机侧与设备侧的并行性。系统级监控由 `cnmon` 承担（相当于 `nvidia-smi`），读寄存器获取利用率、温度、功耗、显存占用等静态与动态信息。这些工具的使用方法和基于它们的调优流程见 7.4 算子与核函数优化/自动调优与调试与跨平台实践。

## 智能计算软件栈与生态差距

一颗芯片要变成一个能用的平台，需要的软件远多于一门语言。这一节先看软件栈由哪些层组成，再看三个具体问题：模型怎么从一个加速器搬到另一个上、主机到底怎么把任务卸载给加速器、以及专用架构相对 CUDA 生态差在哪里。

### 智能计算软件栈的组成

一个成熟的智能计算软件栈自下而上大致分七层。下面用寒武纪 Cambricon Neuware 作为实例，并给出 CUDA 生态的对标组件，这样既具体又便于迁移已有知识：

| 层次 | 职责 | 寒武纪实例 | CUDA 生态对标 |
|---|---|---|---|
| 驱动 | 设备枚举与初始化、内存映射、任务下发、性能监控、虚拟化、跨平台支持 | Driver、CNDrv（驱动接口库）、CNDev（设备接口库） | NVIDIA Driver、CUDA Driver API |
| 运行时 | 设备/队列/内存管理、Kernel 加载与启动 | CNRT、CNRTC（运行时编译库） | CUDA Runtime、NVRTC |
| 编译器与工具链 | 异构混合编译、汇编、调试、剖析 | CNCC、CNAS、CNGDB、CNPerf、CNPAPI/CNPX（剖析接口库）、CNBin（二进制格式库）、CNStudio（IDE 插件）、CNVS（验证套件） | nvcc、ptxas、cuda-gdb、Nsight |
| 高性能算子库 | 常见网络算子与融合算子的最优实现 | CNNL、CNNL-Extra、开源版 MLU-OPS | cuDNN、cuBLAS、CUTLASS |
| 通信库 | 多卡多机集合通信 | CNCL | NCCL |
| 视觉与编解码库 | 图像处理、视频/图片硬件编解码 | CNCV、CNCodec3 | NPP、DALI、NVCODEC |
| 推理引擎与服务 | 图优化、代码生成、模型序列化与部署服务 | MagicMind、CNServing | TensorRT、Triton |
| 框架与生态 | 深度学习框架及分布式训练、应用流水线框架 | Cambricon PyTorch（CATCH）、Cambricon TensorFlow、Horovod、DeepSpeed、vLLM、CNStream | PyTorch、TensorFlow、DeepSpeed、vLLM |
| 监控 | 硬件状态与资源开销 | CNMon（`cnmon`） | `nvidia-smi` |

几点需要强调的结构性事实。

**算子库是框架的底层支撑模块**，不是可选加速项。训推一体框架（Cambricon PyTorch / TensorFlow）之下是 CNNL、CNNL-Extra、CNCL、MagicMind，再往下是 CNRT；视频结构化框架 CNStream 之下是 CNCodec、CNCV、MagicMind，再往下同样是 CNRT。换句话说，整条栈在运行时层收敛到同一个接口。CNNL 覆盖常见网络算子（卷积及其反向、池化及其反向、各类激活及反向、Softmax 及反向、BatchNorm/LayerNorm 前后向、Reduce 类）、矩阵与计算类算子（矩阵乘、张量加减乘、张量逻辑运算、Transpose/Split/Slice/Concat 等变换、三角函数）、循环网络算子（LSTM、GRU）以及框架常用算子（Embedding 前后向、NLLLoss 前后向），支持 INT8/INT16/FP16/FP32 等多种精度和多线程多板卡。CNNL-Extra 则专做融合算子（如 Transformer/BERT 的 Feed-Forward 融合、Attention 融合、前后处理算子；YOLO 的后处理算子）并为用户开放自定义算子入口——融合算子多少，很大程度上决定了栈在真实模型上的端到端性能。

**推理引擎是另一条路径**。MagicMind 采用 MLIR 技术，把 TensorFlow/PyTorch/Caffe/ONNX 训练好的模型转换成统一计算图表示，做端到端的图优化、代码生成和部署，支持 Tensor 形状可变和量化加速；CNServing 则把 MagicMind 序列化模型部署成 gRPC 服务，基于 TensorFlow Serving 架构开发，客户端 API 仍沿用 `tensorflow_serving_api`，这样原先用 TF Serving 部署的用户不改客户端代码就能切换。注意这里体现的是生态兼容策略：**在接口上贴合既有事实标准，把差异吃在自己实现里**。

**通信库的抽象值得单独看**。CNCL 围绕"通信实体"（包含通信内存地址空间、设备、执行队列）构建两个概念：通信域（communication clique，一组通信实体的集合，每个实体在域内有唯一 rank）和通信子（communicator，通常关联一个设备和该设备的一个队列）。使用流程是：每个进程定义一组通信子并设置其关联的设备与队列，调用 `cnclInitComms` 初始化，所有进程内的通信子构成一个通信域；然后按通信目的选择通信原语，用 rank 号标识对端。它支持 PCIe、专用片间互连（MLU-Link）、MLU-Link over RoCE、RoCE、InfiniBand Verbs 和 Sockets 多种互联技术，并能根据芯片互联拓扑自动选择最优通信算法和数据传输路径。一个容易踩的坑是：**通信原语接口正确返回并不表示通信完成**，这取决于接口是同步语义还是异步语义——与队列的异步性是同一类问题。

**应用流水线中的图像处理与编解码组件**往往被忽略，但在真实部署里是瓶颈所在。一条视频分析流水线包含解码、缩放、色彩空间转换、归一化、推理、后处理，如果只有推理在加速器上、前处理在 CPU 上，整条流水线会被 CPU 卡住。所以栈里需要 CNCodec（基于硬件视频/图像编解码加速单元，把视频与图像编解码接口融合）和 CNCV（基于加速器的 2D 图像加速库，提供类似 OpenCV 的接口）。CNCV 的接口命名约定本身就透露了设计重点：`cncv<operation>_<key_description>_<version_description>`，其中 `key_description` 由 batch 描述（`Basic` 单 batch、空表示多 batch 不可变、`Advanced` 多 batch 可变）、ROI 描述、plane 数目（`Pn`）拼成——例如 `cncvResizeConvert_AdvancedROI` 表示支持可变多 batch 与 ROI 的缩放＋转换融合算子。它覆盖算术逻辑运算、数据交换与初始化、颜色模型与采样格式转换、二值化、形态学、几何变换、滤波，以及一类专门的融合算法（`resize_convert`、`crop_mirror_normalize` 等）。这些融合算子的名字就是预处理流水线的名字——把"缩放＋格式转换"或"裁剪＋镜像＋归一化"合成一个算子，省掉的正是中间结果的来回搬运。单算子编程流程与计算核函数同构：初始化设备与队列、创建句柄、查询并分配 workspace 内存、准备输入输出图像内存与指针数组、调用算子、同步队列取结果、释放资源。在此之上 CNStream 用插件化、流水线化的方式把这些能力组合成视频结构化应用，用户按接口开发自定义模块再互相连接。更上层的框架与大模型软件栈见深度学习框架/主流框架与大模型软件栈。

### 模型跨加速器移植

有了栈之后，最常见的实际任务是把一个已经在 GPU 上跑通的模型搬到新加速器上。路径有两条。

**路径一：逐行改写。** 把设备相关的代码一处处改成目标平台的接口：导入平台扩展包（`import torch_mlu`）、设置设备（`torch_mlu.core.set_device(0)`）、把模型和数据搬到设备（`model.to('mlu')`、`images.to('mlu', non_blocking=True)`）、损失函数搬到设备（`criterion.mlu()`）。这条路径的可行性建立在一个前提上：**框架后端的接口语义与 CPU、GPU 保持一致**。平台定制版 PyTorch 借框架自身提供的设备扩展接口，把后端库中的算子操作动态注册进框架，并保证与设备相关接口的语义与 CPU/GPU 一致，还支持 CPU 与设备之间的无缝切换；对后端暂不支持的算子，若已在后端库中注册，则支持自动切换到 CPU 上运行。自动回退是移植期的救命功能（否则一个缺失算子就卡住整个模型），但它也是性能陷阱——每次回退都意味着一次设备到主机的拷贝和一次同步。

**路径二：自动转换工具。** 跑一个脚本把整份源码树转换过来：

```sh
python /torch/src/catch/tools/torch_gpu2mlu/torch_gpu2mlu.py -i src
# 生成 src_mlu/
```

工具做的是机械替换（设备字符串、API 名、扩展模块导入等），生成一份新的源码目录而不是原地修改，这样便于与原版 diff 对比。实践经验是：小模型和结构规整的开源仓库（分类、检测、NLP、分割网络）通常一键转换即可运行；大模型则因为依赖链长，需要先把平台适配版的 `accelerate`、`transformers`、`vLLM` 等依赖装好，再转换上层评测或推理脚本。平台适配版的 vLLM 与社区 vLLM 使用方法一致，这样已部署在 vLLM 上的应用可以较快迁移。TensorFlow 一侧由于平台版只是在原生框架里新增了设备层、内存管理、XLA 后端、框架层算子实现和相关图优化，上层用户用原生 API 开发，模型超参直接复用，移植过程中往往无需修改任何代码。

两条路径之外，真正耗时的是**精度对齐**。常见问题和对应手段：

- *FP16 下溢与舍入*。梯度乘学习率的值往往很小，用 FP16 表示会下溢（小于约 $10^{-24}$ 量级即归零），而且梯度与参数相加时会出现舍入误差（FP16 下 $10^{-3}$ 与 $1$ 相加可能仍得 $1$）。标准对策是三件套：Loss Scale（把 loss 放大 scale 倍，按链式法则各层梯度同步放大落进 FP16 有效范围，更新前再缩回）、FP32 参数备份（前后向用 FP16，另存一份 FP32 参数专用于更新）、精度累加（矩阵乘用 FP16 相乘、FP32 累加中间结果，最后转回 FP16 存储）。混合精度的机制细节见深度学习框架相关小节。
- *算子级精度差异*。某个算子 FP32 正常而 FP16 异常，或者 FP32 本身就与参考实现不一致。定位手段是**算子黑名单**和**逐层 Dump**：把可疑算子加入黑名单强制以 FP32 运行（如 `export TF_MLU_KERNEL_DENY_LIST="Conv2D;Concat"`），若精度恢复则问题定位到该算子的低精度实现；或者固定输入数据和节点参数，逐层打印网络节点的输入输出（`export TF_MLU_DUMP_TENSOR="cpuout,mluout"`）再与 GPU/CPU 对比，找出第一个偏离的节点。"先固定随机性，再逐层二分"是跨平台精度调试的通用方法论。
- *混合精度的算子名单策略*。框架把算子分成四类名单：Allow List（FP16 数值转换安全，强制 FP16，如 MatMul、Conv2D）、Deny List（FP16 不安全，要求 FP32，如 Softmax、Sum、Exp 等规约类）、Infer List（可 FP32 可 FP16，由上游算子类型决定，如 AvgPool、Add、Mul 等元素操作）、Clear List（不改变数值的形状类操作，如 Concat、Transpose）。图优化器用深度优先搜索遍历计算图，按名单给节点染色，再根据上下游颜色确定 Infer/Clear 节点的归属，最后在不同颜色节点之间插入 cast 节点。移植时如果平台的名单与 GPU 不一致，就会出现精度或性能差异，所以平台通常明确声明"各名单的算子列表与 GPU 一致"。

移植成功的判据是精度与性能双达标。以 ResNet50 在 ImageNet2012 上的训练为例，一次成功移植的结果形如：GPU 的 top1/top5 为 0.7601/0.9296，目标加速器为 0.7610/0.9292——在同样 epoch 下 loss 曲线与 top1/top5 都对齐，这才叫移植完成。

### 主机向加速器卸载任务

前面一直把 `<<<>>>` 当作一个黑盒。它底下发生的事情，在运行时库被层层封装的平台上不容易看清，但在一个结构简单、文档公开的研究型异构系统里可以看得很完整。这里用 POWER8＋FPGA 上的 PULP 集群作为例子，它的卸载机制把问题暴露得最彻底。

系统结构是：主机通过 PCIe 与 FPGA 相连，FPGA 上用 CAPI（coherent accelerator processor interface）作为用户空间程序与可重构逻辑之间的通信抽象，主机侧有 `libcxl` 用户态库，加速器侧有 IBM 提供的 PSL 硬核。CAPI 由五条通道组成：J（job，复位与工作描述符）、C（command，读写请求、缓存控制、中断）、B（buffer，读写数据）、R（response）、MM（MMIO 侧信道，用于配置与寄存器读写）。加速器可以通过 C/B/R 完整访问主机用户内存空间，而主机只能通过 MM 访问加速器里少数几个寄存器——注意这个不对称性，它决定了卸载协议必须由加速器主动"取"而不是主机主动"推"。

卸载要解决的第一个问题是**怎么把要执行的代码送进加速器**。困难有三：所有核启动时都从同一个内部地址开始取指；核不能直接从主机内存执行代码，程序必须先在加速器本地内存里；又不希望把每个 kernel 都编进 FPGA 比特流（那样改一行代码就要重新综合）。解决方案是经典的两级引导：在比特流里固化一个引导程序（bootloader）放在 ROM 里，每次卸载时把要执行的二进制随工作描述符一起送过去，由引导程序把二进制从主机内存搬进加速器内存。

第二个问题是**一次只能传一个 64 位指针**，而一次 memcpy 至少需要源地址、目的地址、长度三个参数。解决方案是**工作描述符**（work element descriptor，WED）：在主机内存里准备一个小结构体，把所有信息都放进去，只把这个结构体的指针传给加速器；加速器拿到指针后第一件事就是把 WED 本身 DMA 搬到自己的便笺里。

```c
// 主机侧：描述一次任务的全部参数
struct wed {
  uint64_t num_words;
  float   *input;
  float   *output;
  uint64_t done;        // 加速器写这个字段（或发中断）来通告完成
};
```

把二进制加载进来的完整流程是：

1. 主机把 ELF 二进制读入内存。
2. 解析 ELF 头（ehdr）与程序头（phdr），它们描述了所有需要加载的段。
3. 把各段的偏移和大小填进一张段表，每项记录源地址（主机内存）、目的地址（加速器内存）、源大小、目的大小；再构造一个 WED 指向这张段表，WED 里同时带上要传给被加载程序自己的那个 WED 指针。
4. 把 WED 作为 job 送给加速器；主机侧的 job 被放进一个 WED FIFO，加速器可以从里面取（由中断唤醒）。
5. 加速器上只有 cluster 0 的 core 0（fabric controller）是活跃的，其余核等待。它等到 WED 指针后，用 DMA 把 WED 从主机内存搬进便笺，再用 DMA 把段表搬进便笺。
6. 按段表逐段搬运：每段分块 DMA 进便笺里的缓冲区，再把这一块 DMA 写到加速器内存空间里正确的目的地址。
7. 全部段就位后，所有核跳到加载好的二进制的入口开始执行。

这一整套被封装成一个库（`liboprecomp`），接口分成两组：二进制加载解析（`opc_kernel_new`、`opc_kernel_load_file`、`opc_kernel_load_buffer`、`opc_kernel_free`）和卸载（`opc_dev_new`、`opc_dev_open_any`、`opc_dev_open_path`、`opc_dev_launch`、`opc_dev_wait`、`opc_dev_wait_all`、`opc_dev_free`）。用户代码于是只有八步：建 kernel、加载二进制、建设备、打开设备、卸载 kernel、等完成、销毁设备、销毁 kernel——形式上与 `cnrtSetDevice` + `cnrtInvokeKernel` + `cnrtQueueSync` 几乎一样。

从这个例子可以提炼出三条对任何加速器都成立的结论。**第一，Kernel 启动的本质是"主机在共享内存里准备好描述符，加速器把代码和数据 DMA 进本地存储后跳转执行"**，三尖括号语法糖隐藏的就是这件事；fatbin 里按架构挑一份二进制、运行时把它加载到设备，与这里的 ELF 解析＋分段 DMA 是同一件事的不同封装程度。**第二，地址空间的割裂是硬约束**：PULP 的核是 32 位的，无法直接访问主机的 64 位地址空间，解决办法是把系统级互连选择性地扩展到 49 位、用最高位决定访问主机内存还是本地内存，并把 DMA 引擎扩展到 64 位——但核本身仍然只能操作紧耦合数据存储（TCDM），所以**必须先 DMA 再算**。这与前面 MLU 上"张量指令只能吃 NRAM 上的数据"是同一个约束的不同表现。**第三，完成通知需要显式协议**：加速器必须通过写 WED 里的某个字段（并可能发中断）来通告完成，主机侧要么轮询那个字段要么等中断。队列同步接口底下是同一个机制。DMA 引擎能做非阻塞拷贝，这既是双缓冲（搬下一块的同时算当前块）的基础，也是为什么必须显式等待 DMA 完成（`plp_dma_wait`）的原因。

### DSA 与 CUDA 生态的差距

最后回答一个绕不开的问题：既然专用架构在芯片层面能做到更高的峰值算力和能效，为什么它们用起来普遍比 GPU 难？一种流行的归因是"生态投入不够"，但更准确的分析要落到架构与编程模型的耦合上。

**一个反直觉的判断：CUDA 的成功不在于它暴露了多少硬件细节，而在于它用 SIMT 架构掩盖了流水编排。** 英伟达为了维护 CUDA 生态，对 SIMT 硬件架构做过调整和取舍，保留 SM、Warp、Thread 这套线程分层概念，近几年架构没有大改，主要是在维护对外抽象的稳定与易用。反过来，DSA 之所以在硬件指令和设计上更激进，并不是因为它的软件体系做得好，而是因为一开始就没太多考虑编程体系的问题，自然也没有为软硬件协同而承担架构约束。这个"自由"的代价后来由用户支付。具体差距可以从四个方面看。

**流水编排。** 程序执行最大的瓶颈是访存和控制流。单线程 CPU 用分支预测、超前执行、缓存、预取来缓解；SIMD 往往依赖 CPU 自身的乱序、投机、缓存和预取能力；GPU 则依靠多线程交错执行来提升整体并行度。DSA 硬件的裸接口一般是每个核一个线程，线程内串行发出 DSA 指令，指令在硬件上分发到不同的指令执行流水线，正确性部分靠软件同步、部分靠硬件保证——也就是本小节前面讲的那套 `__memcpy_async` ＋ `__sync_io` 的编程方式。问题在于：**开发者和编译器只能基于静态信息做流水编排，而 GPU 的 Warp Scheduler 是基于运行时的具体信息做掩盖**。静态编排很难做到足够均衡，资深开发者也很难把流水排得足够好；一旦遇到有依赖的指令，基础性能就非常差。这不是努力程度的问题，而是信息可得性的问题。

**SIMT 前端。** CUDA 的线程块内部有很多并行线程，隐式分成若干 Warp，每个 Warp 内部是串行交错的访存与计算；Warp Scheduler 动态交错执行，Warp0 流水阻塞就切到 Warp1，于是指令流水阻塞被隐式掩盖，开发者什么都不做就能得到不错的性能。DSA 架构同样可以引入 Warp Scheduler，让每个核执行多个线程相互掩盖流水阻塞——代价是增加前端硬件开销，收益是把"写多线程"这个简单接口暴露给用户，由硬件去做掩盖。公平地说，CUDA 并没有解决 DSA 指令掩盖问题，它只是给了开发者一个 Warp 概念并透传指令 API 来解决表达和使用问题，所以 CUDA 的上手门槛其实也不低，前期仍需充分了解 GPU 硬件细节。

**分支容忍。** SPMD（single program multiple data）编程模型对分支和控制流的高容忍度是易用性的重要支撑。GPU 可以让线程在 Warp-base SIMD 上执行不同分支，每个线程都能执行带条件的控制流指令，不同线程可以走不同的控制流路径；代价是 Warp 内线程分叉时发生分支执行冲突，不同路径只能在不同时间执行，时耗增加——所以也不推荐在 CUDA 里写大量 if/else。学术界提出过动态 Warp 合并/重组（dynamic warp formation/merging）：在分支后把正在等待的若干 Warp 中执行相同指令的线程动态组成新的 Warp，填上因分支造成的空闲时钟周期。SIMD 硬件上要达到类似效果，可以用 predicate/mask、gather/scatter 指令和访存合并（memory coalescing），由编译器实现从而让开发者无感；但在 SIMD 线程数量有限的情况下，性能提升可能是个难题。

**主从交互。** CUDA 提供了主机与设备之间便利的 C++ 交互方式，而这部分实现机制与 SIMT、SIMD、DSA 的硬件架构本身没有太多关系——也就是说，**它是可以被直接借鉴的，而且确实被借鉴了**：BANG C 在这一层明确参考了 CUDA Runtime 的设计。这解释了一个现象：各家加速器的主机侧 API 看起来都很像 CUDA，但设备侧语言差异巨大。因为主从交互可以照搬，而设备侧编程模型与硬件执行模型强耦合，照搬不了。

易用性的差异也可以从用户分层来看。按使用难易把 CUDA 用户分三阶：初阶用户掌握并行编程能力、了解 SIMT 基础架构，就能拿到并行指令、流水掩盖、并行计算这三部分性能——对初阶用户而言 CUDA 的易用性是极致的，随手写一个简单算子就能获得比 CPU 高 5~10 倍的性能；中阶用户进一步运用切块（tiling）和流水（pipeline）能力获取更高收益；高阶用户深入 SIMT 微架构细节，解决 bank 冲突、精细化流水掩盖、精细化指令使用、极致切块策略，实现极致性能。关键差别在初阶：**DSA 上的初阶用户拿不到"随手就有"的性能**。前面那套必须手写的搬入—计算—搬出结构，就是初阶门槛本身。

这个代价是可以量化的。在同一块加速卡上做长度 1000 万的单精度向量加法，逐步优化的实测结果大致是：纯标量实现约 8.0×10⁶ μs，访存效率与计算效率都在 10⁻⁵ 量级；改成向量（张量化）实现后降到约 4452 μs；再排软件流水降到约 4283 μs；最后拆到多核并行降到约 450 μs，访存效率约 0.87、计算效率约 0.022。**从最朴素的正确实现到调优后的实现相差约一万七千倍**，而其中仅"把标量循环换成向量指令"一步就贡献了三个数量级。在 CUDA 上同样的程序，初阶写法与调优写法的差距通常只有几倍到几十倍。这就是"初始性能"差异的真实量级，也解释了为什么专用架构的用户常常抱怨"能跑但跑不快"。（注意这个例子里向量加法本身是访存受限的，计算效率低是算法特性而非实现缺陷；完整的瓶颈分析方法见 7.4 算子与核函数优化。）

那么出路在哪里？公开讨论中给出的方向有两条。**架构层面**：在硬件设计上解决 SIMD 数据通路的流水编排问题，实现架构层面的隐式流水编排机制。值得注意的是，提出一个形式上与 SPMD 没有关系、而易用性堪比 CUDA 的编程模式是可能的；但反过来，如果核心问题（流水编排与指令掩盖）没有解决，那么即使提出形式上与 CUDA 类似的编程模型，仍然会有易用性问题，开发者很难获得足够好的初始性能。**换皮不解决问题，这是最重要的一条结论。** **生态层面**：一方面建立一套开放的软硬件架构，联合其他 DSA 架构共同对抗 CUDA 生态；另一方面明确面向不同层级开发者的易用性目标和软件开发形态——初阶用户要的是开箱可用的算子库与框架集成，中阶用户要的是可控的切块与流水原语，高阶用户要的是能摸到微架构的底层接口，这三者需要分别设计而不是指望一套接口通吃。

本小节讲的那些看起来琐碎的东西——地址空间修饰符、三级同步原语、fatbin、算子黑名单、gpu2mlu 脚本——每一个都是在填这些鸿沟中的某一条缝。昇腾平台的 CANN 与 AscendCL 如何回答同样的问题，见本节小节 4（昇腾与达芬奇架构）。

## 参考来源

- 中科院计算所《智能计算系统》课程（陈云霁、李玲、李威等），第八章「智能编程语言」讲义（2024 年春季）：为什么需要智能编程语言、智能计算系统抽象架构、智能编程模型、智能编程语言基础、智能应用编程接口、BANG 异构编程实例、智能应用功能调试、智能应用性能调优、智能编程语言的应用。
- 中科院计算所《智能计算系统》实验教程第 2 版，第 5 章「实验：智能编程语言」（2024 版）：BANG C 算子开发与集成实验、智能编程语言性能优化实验（含 CNCC 编译选项、CNGDB 调试流程、MLU-OPS 算子库结构、MLU 并行内置变量、Notifier 接口）。
- 中科院计算所《智能计算系统开发与实践》课程（张欣），第一章「软件工具链」讲义（2025 年春季）：硬件抽象模型与抽象存储模型、数据迁移与访存一致性、软件栈架构与组件、BANG 语言语法支持与异构编程流程、任务规模与任务类型、任务映射与任务队列、CNCC/CNGDB/CNPerf、框架与算子库（CNNL、CNNL-Extra、CNCV、CNCodec、CNStream、CNCL、MagicMind、CNServing、CNMon）、混合精度与量化、性能调优案例。
- 中科院计算所《智能计算系统开发与实践》课程（张欣），「基于智能计算系统的自定义场景应用开发实验」讲义（2025 年春季）：小模型与大模型平台移植、gpu2mlu 转换工具、基于 transformers 与 vLLM 的移植流程、cnmon 环境监测。
- 中科院计算所《大模型研讨课》（文渊博），「大模型系统软件」讲义（2024 年 12 月）：大模型系统软件的分层组成（训练/推理框架、深度学习编程框架、AI 编程语言、AI 编译器、AI 加速库、通信库、深度学习处理器）。
- 《AI 系统》开源教程（ZOMI），第二篇「硬件」之「国产 AI 芯片——寒武纪介绍」：MLU 核心架构、软件栈组成与 CUDA 生态对标、存储层次、BANG C 编程示例。
- 《AI 系统》开源教程（ZOMI），第二篇「硬件」之「思考——从 CUDA 对 AI 芯片思考」：SIMT 与 CUDA 的关系、DSA 硬件执行方式、CUDA 客户能力区分、流水编排、SIMT 前端硬件、分支预测机制、交互方式。
- PULP 平台 HiPEAC 2019 RISC-V Workshop 讲义（F. Schuiki 等），「PowerPULP」：CAPI 通道与 libcxl、PULP 与 CAPI 的集成、内存映射、卸载与引导流程（ELF 解析、段表、工作描述符、DMA 分段搬运）、liboprecomp API 与 DMA 练习。
