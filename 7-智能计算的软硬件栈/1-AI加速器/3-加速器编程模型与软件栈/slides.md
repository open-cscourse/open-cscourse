# 加速器编程模型与软件栈

## 本小节的位置

- 小节 1：为什么要专用加速器、DLP 数据流
- 小节 2：运算单元、片上存储、多核组织
- 本小节：**程序员看到的加速器**
    - 抽象硬件模型与异构编程
    - 核函数编程与运行时管理
    - 软件栈与生态差距
- 写算子、调算子：见 7.4 算子与核函数优化

## 一块芯片不等于一个平台

- 没有语言 → 写不出来
- 没有编译器与运行时 → 跑不起来
- 没有算子库与框架 → 用不起来
- 没有调试与剖析工具 → 修不动
- 本小节实例：抽象 DLP 模型 + 寒武纪 MLU / BANG C
- 概念与 CUDA、CANN、HIP、SYCL 一一对应

## 为什么需要抽象硬件模型

- 矛盾：硬件每代都变，用户代码活很久
- 直接暴露物理资源 → 换代即重写
- 完全隐藏硬件 → 写不出"搬到片上再算"
- 折中：保留结构，参数化数量
    - 层次、并行度、存储层次、同步边界
    - 核数、簇数、容量由内建变量与宏给出

## 五层抽象硬件模型

| 层 | 名称 | 计算单元 |
|---|---|---|
| 0 | 服务器级 | PCIe 互连的多块板卡 |
| 1 | 板卡级 | 板上一到多颗芯片 |
| 2 | 芯片级 | 多个处理器簇 |
| 3 | 处理器簇级 | 簇内若干核 |
| 4 | 处理器核级 | 标量/向量/张量单元 |

## 模型的递归性质

- 每层 = 控制单元 + 存储单元 + 若干计算单元
- 每个计算单元 = 下一层完整的三件套
- 叶节点 = 真正执行运算的加速器核
- 后果一：扩算力 = 在某层加计算单元，上层代码不变
- 后果二：同步也是层次的 → 至少三级同步原语

## MLU 上的 level 3 / level 4

- 4 个 MLU Core（IPU）构成一个 Cluster
- MLUv02 起每簇多一个 Memory Core（MPU）
- 簇内一块 SRAM，被 MPU 与 4 个 Core 共享
- Memory Core 不能做向量/张量计算
    - 只做 SRAM ↔ DDR、SRAM ↔ Core 搬运
- MLUv02 之前没有 MPU，也没有 Cluster

## 抽象存储模型

基本约束：越往核里，延迟越低、带宽越高、容量越小

| 名称 | 位置 | 作用域 |
|---|---|---|
| GPR | 核内 | 核私有 |
| NRAM / WRAM | 片上 | 核私有 |
| SRAM | 片上 | 簇内共享 |
| L2 Cache | 片上 | 全片共享，硬件一致 |
| LDRAM | 片外 | 核私有 |
| GDRAM | 片外 | 全局共享 |

## 两个容易混的名字

- SRAM 的 S 是 **Shared**，不是 Static
    - 程序员可见的簇内便笺 ≈ GPU shared memory
- L2 Cache 才是硬件管理、程序员透明的那一级
- 典型容量（MLUv3）：NRAM 768 KB、WRAM 1 MB、SRAM 4 MB
- 容量与设计权衡见小节 2

## 数据迁移：隐式与显式

- **隐式**：标量借 GPR 完成
    - GDRAM 标量赋给 LDRAM 变量 → 编译器插 load/store
- **显式**：向量与张量必须用户调 `__memcpy`
- 主机 ↔ 设备 DRAM 也必须显式拷贝
- 编译器不会替你把张量搬上片

## 访存一致性

| 存储 | 一致性 |
|---|---|
| NRAM / WRAM | 跨核隔离；核内跨流需软件同步 |
| LDRAM | 跨核隔离；核内硬件保序 |
| SRAM | 并发访问需软件插同步 |
| GDRAM | 并发访问需核间同步 |
| L2 Cache | 硬件保证 |

"写完就能读到"在这里基本不成立

## 三大鸿沟

- **语义鸿沟**：语言的核心语义层次太低
- **硬件鸿沟**：便笺与低位宽单元描述不出来
- **平台鸿沟**：功能与性能都不可移植
- 结论：领域专用语言是必经之路

## 语义鸿沟

以卷积为例

- C++ 标量语义：七重循环
- Python / NumPy 向量（array）语义：四重循环
- 有 Tensor 类型和 Conv 语义：一条语句
- 层次越低
    - 用户手写的索引越多
    - 编译器看到的意图越少 → 映射不到张量单元

## 硬件鸿沟

- 存储：程序员可见的便笺（SPM），不是透明 Cache
    - 于是"放在哪一级"必须写进程序
    - 而 C 的指针不带地址空间
- 计算：FP16 / BF16 / INT8 / INT4 / Binary
    - 传统语言主要只有 INT 和 FP32
- 代价是数量级的，不是百分点

## 硬件鸿沟的量化

经典矩阵乘实验

- Python/Java → C：约 47 倍
- 再利用并行度 + 存储层次 + 向量指令
    - 相对 Python/Java 约 6 万倍量级
- 语言表达能力的缺失 = 几个数量级

## 平台鸿沟

- **功能可移植性**：专用语言写的程序能否在别的平台跑
    - 调了 AVX intrinsic 的矩阵乘在 ARM 上编不过
- **性能可移植性**：调优好的程序换代后还快不快
    - 硬编码核数、容量、对齐的代码换代即崩
- 理想做法：抽共性 → 把性能关键特征作为语言特性

## 异构并行编程模型的两类做法

| 语言 | 类别 | 主要考量 |
|---|---|---|
| OpenCL | 语言扩展 | 任务划分+数据分布、通信、同步 |
| CUDA | 语言扩展 | 任务划分+数据分布、通信、同步 |
| Copperhead | 新语言 | 任务划分为主 |
| Merge | 新语言 | 任务划分为主 |

主流是扩展 C/C++：CUDA C、BANG C、Ascend C

## 异构计算系统的组成

- **通用处理器**＝控制设备＝主机端（host）
    - 控制、调度、串行逻辑
- **领域处理器**＝从设备＝设备端（device）
    - 大规模并行与领域专用计算
- 总线（PCIe 等）相连，协同完成任务
- GPU / FPGA / TPU / DLP 为核心的系统同构

## 编译器支持的四件事

- **任务划分**：给用户划分接口，编译器落到并行架构
- **数据分布**：按算法与架构选分布，指导后续优化
- **数据通信**：支持多级地址空间声明
- **并行同步**：提供同步机制支持

编译器支持是异构编程模型的核心

## 运行时支持

- 完成任务映射与调度
    - 任务在哪个设备、哪个计算单元、以何顺序执行
- 主机端：控制部分与串行任务
- 设备端：计算部分与并行任务

## 通用智能编程模型多出什么

- Kernel 函数定义：设备端的核心计算任务
- 编译器支持：如何高效翻译成目标代码
- 运行时支持：如何映射到计算单元
- 关键增量：**语言内建神经网络语义**
    - `__matmul`、`__mlp`、`__conv`
    - 由编译器翻译为底层张量指令
    - 这是对语义鸿沟的直接回应

## 分离式编程

- 主机端代码与设备端代码分开编译、最后链接
- 但可以写在同一个文件里（`.mlu`）
- 拆分由编译器前端自动完成
- 用户看到的是一份源码，工具链看到的是两条流水线

## 编译链接流程

1. `cncc` 前端把 `foo.mlu` 拆成主机源码 + 设备源码
2. 主机源码 → clang/LLVM → 主机目标文件
3. 设备源码 → LLVM → MLISA 汇编 → CNAS → 设备目标文件
4. 多架构设备目标文件 → 设备链接器 → **fatbin**
5. fatbin 包装成主机可识别的目标文件
6. 主机链接器把三者 + 运行时库链成可执行程序

中间表示：`.ll` → `.s` → `.o` → fatbin

## fatbin 的意义与代价

- 一份可执行文件携带多代硬件的二进制
- 运行时按实际设备挑对应那一份
- 功能可移植性的工程实现
- 代价：体积随支持架构数线性增长
- 编译器特有优化：**地址空间推断**
    - 在用户没写满修饰符处推断指针指向哪一级

## 常用编译选项

| 选项 | 作用 |
|---|---|
| `--bang-mlu-arch=mtp_372` | 架构号，可重复以生成 fatbin |
| `-O0..-O3` | 优化级别，**默认 -O0** |
| `-g` | 调试信息，目前只能与 -O0 配合 |
| `-S` / `-c` / `-E` | 只做到汇编/编译/预处理 |
| `--bang-device-only` | 只编设备侧，配 -S 出 MLISA |
| `--bang-stack-on-ldram` | 栈放 LDRAM（默认 NRAM） |
| `-###` | 打印编译子命令行 |

## 混合编译与分步编译

```sh
# 混合编译
cncc vecadd.mlu -o vecadd --bang-mlu-arch=mtp_372 -O3

# 分步编译（算子打包成动态库的标准做法）
cncc vecadd.mlu -o vecadd.o --bang-mlu-arch=mtp_372 -c -fPIC
g++ vecadd.o main.cpp -lcnrt \
    -I /usr/local/neuware/include -L /usr/local/neuware/lib64 -o vecadd
```

最后链接的是**运行时库** → 加载与启动都在主机端完成

## 核函数的定义

```c
__mlu_entry__ void MatMul(half *dC, const half *dA,
                          const half *dB, int m, int n, int k);
__mlu_func__  void LoadTile(half *dst, const half *src, int bytes);
```

- Kernel 入口有且仅有一个，返回值必须 `void`
- Kernel 只能由主机调用，不能设备端调用
- `__mlu_func__` 反之：只能被设备端函数调用

## 两种启动写法

```c
ret = InvokeKernel((const void *)MatMul, dim, ktype, args, 0, queue);
// 等价于
MatMul<<<dim, ktype, queue>>>(dC, dA, dB, m, n, k);
```

- 三尖括号是编译器与运行时配合的语法糖
- 主机端异步执行，返回错误码

## 两个必须分清的参数

- **任务规模**（task dimension）：任务怎么划分
    - 逻辑并行度，三维网格 `dim.x/y/z`
- **任务调度类型**（function type）：需要多少硬件
    - 物理并行度，BLOCK / UNIONn
- 二者的比值 = 每个物理核串行承担的批数

## 任务切分内建变量

| 变量 | 含义 |
|---|---|
| `taskDimX/Y/Z` | 三方向任务规模 |
| `taskDim` | $taskDimX \times taskDimY \times taskDimZ$ |
| `taskId` | 降维线性编号，$[0, taskDim-1]$ |
| `coreDim` / `coreId` | 簇内核数 / 核在簇内编号 |
| `clusterDim` / `clusterId` | 本次调用占的簇数 / 簇编号 |

$taskId = taskIdZ \cdot taskDimY \cdot taskDimX + taskIdY \cdot taskDimX + taskIdX$

## taskId 是多核编程的支点

- 所有核跑同一份代码
- 差异化处理全靠 `taskId` 索引自己那块数据
- 与 CUDA 的 `blockIdx.x * blockDim.x + threadIdx.x` 同构
- 区别：一个 task 对应一个核（向量/张量粒度）
    - CUDA 的 thread 是标量粒度
- 这个粒度差是后面 SIMT / DSA 讨论的根源

## 「存疑」clusterDim 的定义

- 多数材料：本次 Kernel 启动所需的簇数（UNIONn 的 n）
- 另有一处表格写作"芯片内的 Cluster 个数"
- 同一材料的示例（Union2 时 `clusterDim = 2`）支持前者
- 本小节按前者叙述

## 任务调度类型

- `BLOCK`
    - 单核任务，至少占一个核
    - 不支持共享 SRAM，不支持跨簇通信
- `UNIONn`（n = 1, 2, 4, 8…，必须是 2 的幂）
    - 占 n 个 Cluster；UNION1 = 4 核，UNION2 = 8 核
- 只有空闲资源 ≥ 调度单位时才会被调度

## 规模可以超过资源

- `taskDim = 16`，调度类型 UNION2（一次 8 核）
- 调度器把同一份 Kernel 在时间上执行两轮
- `taskDim` = 逻辑并行度
- 调度类型 = 物理并行度

## 配规模的例子

长度 16384 的向量加，选 UNION2（8 核）

- `dim = {8, 8, 4}` → `taskDim = 256`，每 task 处理 64 个元素
- `dim = {8, 4, 2}` → `taskDim = 64`，每 task 处理 256 个元素
- 每 task 处理多少 → 决定 NRAM 缓冲区多大
- 所以任务规模与片上容量是耦合的，不能乱填

## 队列的三条性质

- **串行性**：同一队列内按下发顺序串行执行
- **异步性**：下发即返回，控制流回到主机
    - 要等完成须显式 `QueueSync`
- **并行性**：不同队列中的任务并行执行
- 想并行就建多个队列

## 任务映射时序：设定

设备只有 4 个 Cluster，同一队列依次异步发射

- K1：UNION2
- K2：UNION1
- K3：UNION4
- 三者之间无数据依赖

## 任务映射时序：推演

- 三次发射都异步 → 几乎同时进队列
- K1 取出：4 簇全空，立刻执行，占 2 簇
- K2：只需 1 簇，还剩 2 → 也几乎同时开始，共占 3 簇
- K3：需要 4 簇，只剩 1 → **等待**
- 直到 K1、K2 都结束、4 簇全空才开始
- 若 `taskDim` 超出调度类型，还会在时间上重复多轮

## 从这个例子学到三件事

- 调度类型越大越容易被饿着
    - 若干 UNION1 反而能把设备填满
- 阻塞有两个独立原因
    - 同队列前序未完成 / 资源凑不齐
- 同步接口的调用位置是语义的一部分
    - 放在发射中间会把本可并行的发射串行化

## 用队列表达依赖

- K1、K3 同队列 → K3 必须等 K1
- K2 另一队列 → 可与 K1 或 K3 并行
- h2d / compute / d2h 三条队列排流水
    - 隐藏 PCIe 传输时间
- 对应 GPU 的 stream / event：见 GPU 体系结构与编程

## BANG C 的语言扩展：五类

- 函数修饰符
- 地址空间修饰符
- 基础数据类型（低位宽）
- 宏与架构查询
- 内建变量与内建函数

同时禁用了不适合异构环境的部分 C++ 特性

## 函数修饰符

- `__mlu_entry__` / `__mlu_global__`：Kernel 入口
- `__mlu_func__`：设备侧内联函数
- Kernel 只能主机调；`__mlu_func__` 只能设备调

## 地址空间修饰符

| 修饰符 | 存储 | 作用域 |
|---|---|---|
| `__nram__` | NRAM | 核私有 |
| `__wram__` | WRAM | 核私有 |
| `__mlu_shared__` | SRAM | 簇内共享 |
| `__ldram__` | LDRAM | 核私有片外 |
| `__mlu_device__` | GDRAM | 全局共享 |
| `__mlu_const__` | GDRAM 常量 | 所有 task 共享 |

## 片上变量不会自动初始化

- `__nram__` / `__ldram__` / `__mlu_device__`：需显式赋初值
- `__wram__` / `__mlu_shared__`：不支持初始化
- 里面是上一个 Kernel 留下的垃圾，不是零
- 实际开发中极常见的 bug 来源

## 基础数据类型

| 类型 | 长度 | 说明 |
|---|---|---|
| `half` | 2 B | IEEE-754 fp16 |
| `float` | 4 B | IEEE-754 fp32 |
| `bfloat16_t` | 2 B | 1 符号 / 8 指数 / 7 尾数，v03 起 |
| `int8` / `int16` | 1/2 B | 定点，尾数 + 指数(scale) |

类型可用性取决于架构号 → 平台鸿沟的直观体现

## 宏与架构查询

- `__BANG_ARCH__`：区分架构走不同接口
- `__MLU_NRAM_SIZE__` / `__MLU_SRAM_SIZE__` / `__MLU_WRAM_SIZE__`
    - 单位 KB，可用来声明片上数组
    - **要给编译器留余量**，开满会失败
- 作用：容量作为编译期常量参与切块
    - 而不是写死数字 → 换代不改代码

## 跨层次搬移：`__memcpy`

```c
__memcpy(nram_src,  gdram_src, bytes, GDRAM2NRAM);
__memcpy(wram_w,    gdram_w,   bytes, GDRAM2WRAM);
__memcpy(sram_buf,  gdram_src, bytes, GDRAM2SRAM);
__memcpy(nram_buf,  sram_buf,  bytes, SRAM2NRAM);
__memcpy(gdram_dst, nram_dst,  bytes, NRAM2GDRAM);
```

三种片上 + 两种片外 → 十余种方向，全用枚举表达

## 搬移的两个扩展维度

- **同步 / 异步**
    - `__memcpy_async` 发起后立即返回
    - 必须配 `__sync_io` 才能确认到位
    - 软件流水建立在它之上
- **多维搬移**：1D / 2D / 3D 跨步拷贝
    - 能用 1D 就不要用 2D/3D
    - 必须用时让最低维切片尽量大
    - 最低维长度为 1 的 2D 拷贝可占 98% 以上时间

## 标量计算语句

- 两种形式：运算符号、内建函数（`abs`/`max`/`min`）
- 由编译器映射到标量计算单元
- 吞吐远不及张量，但通用灵活
- 用来算地址、算循环边界、做控制流判断

## 张量计算语句

```c
__vector_add(DType *dst, const DType *l, const DType *r, int n);
__vector_mul(DType *dst, const DType *l, const DType *r, int n);
__vector_relu(DType *dst, const DType *src, int n);
__vector_argmax(DType *dst, const DType *src, int n);
```

直接映射到张量计算单元，直接对精度类型与语义类型操作

## BANG 数学库：代表性接口

| 接口 | 语义 |
|---|---|
| `__bang_add` | 向量对位加 |
| `__bang_mul_scalar` | 向量乘常数 |
| `__bang_cycle_add` | 分段广播加 |
| `__bang_transpose` | `src[h][w]` → `dst[w][h]` |
| `__bang_matmul` | 左行优先 NRAM、右列优先 WRAM |
| `__bang_maxpool` / `_index` | 池化值 / 池化下标 |
| `__bang_fusion` | 三向量乘加/乘减/加乘/减加 |

## 结果被打包进输出缓冲区

```c
__bang_max(dst, src, n);
half  maxVal = dst[0];
uint16_t idx = ((uint16_t *)dst)[1];

__bang_count(dst, src, n);
uint16_t cnt = ((uint16_t *)dst)[0];
```

- 张量单元一次写回一整块便笺
- 没有"返回标量"这种便宜操作 → 按约定偏移去读

## 使用约束是接口的一部分

- 源和目的通常都要在 NRAM 上（权值在 WRAM）
- 数据类型必须一致
- 长度最好满足对齐要求（如 64 元素）
- 不满足：要么编译报错，要么性能大跌
- 融合接口的存在说明瓶颈在哪
    - `add` + `mul` → 一条 `fusion`，省一次 NRAM 中转

## 单核向量加法

```c
__mlu_entry__ void VecAdd(float *dst, const float *a, const float *b) {
  __nram__ float na[LEN], nb[LEN], nc[LEN];
  __memcpy(na, a, LEN * sizeof(float), GDRAM2NRAM);
  __memcpy(nb, b, LEN * sizeof(float), GDRAM2NRAM);
  __bang_add(nc, na, nb, LEN);
  __memcpy(dst, nc, LEN * sizeof(float), NRAM2GDRAM);
}
```

**搬入 → 计算 → 搬出**：几乎所有核函数的骨架

## 多核向量加法

```c
__mlu_entry__ void VecAddMC(float *dst, const float *a, const float *b) {
  __nram__ float na[PER_TASK], nb[PER_TASK], nc[PER_TASK];
  const int off = PER_TASK * taskId;
  __memcpy(na, a + off, PER_TASK * sizeof(float), GDRAM2NRAM);
  __memcpy(nb, b + off, PER_TASK * sizeof(float), GDRAM2NRAM);
  __bang_add(nc, na, nb, PER_TASK);
  __memcpy(dst + off, nc, PER_TASK * sizeof(float), NRAM2GDRAM);
}
```

核函数几乎不变，只是用 `taskId` 把数据切开

## 两个实践要点

- **余数处理**
    - 不能整除时加分支处理尾部
    - 向量调用长度向上对齐，搬移长度仍为 `rem`
- **片上容量约束**
    - NRAM 装不下就再套一层循环切块
    - 块大小写成由容量宏推导的形式，不写常数

## 切块 + 尾部骨架

```c
const int limit = FLOOR_ALIGN(MAX_NRAM_SIZE / 2, 64) / sizeof(T);
for (int i = 0; i < repeat; i++) {          // repeat = (N/taskDim)/limit
  __memcpy_async(nram_in, in + off + i * limit, ..., GDRAM2NRAM);
  __sync_io();
  __bang_active_sigmoid(nram_out, nram_in, limit);
  __sync_compute();
  __memcpy_async(out + off + i * limit, nram_out, ..., NRAM2GDRAM);
  __sync_io();
}                                           // 余数 rem 另走一分支
```

重排这几句即得软件流水 → 调优细节见 7.4

## 运行时接口对照

| 类别 | 抽象 | CNRT |
|---|---|---|
| 设备 | `GetDevice`/`SetDevice` | `cnrtGetDevice`/`cnrtSetDevice` |
| 队列 | `QueueCreate`/`Sync`/`Destroy` | `cnrtQueueCreate`/… |
| 设备内存 | `devMalloc`/`devFree` | `cnrtMalloc`/`cnrtFree` |
| 拷贝 | `Memcpy(..., dir)` | `cnrtMemcpy(..., DIR)` |
| 启动 | `InvokeKernel` / `<<<>>>` | `cnrtInvokeKernel` / `<<<>>>` |
| 计时 | Notifier | `cnrtPlaceNotifier` |

## 主机端九步模板

1. 查询并选择设备（初始化可隐式完成）
2. 创建队列（默认异步）
3. 设置任务规模 `cnrtDim3_t`
4. 设置任务调度类型 `cnrtFunctionType_t`
5. 准备数据、设备内存、H2D 拷贝
6. `<<<dim, ktype, queue>>>` 发射
7. `cnrtQueueSync`
8. D2H 拷回并校验
9. 释放队列、设备内存、主机内存

## 主机端代码：准备

```c
cnrtSetDevice(0);
cnrtQueue_t q;  cnrtQueueCreate(&q);
cnrtDim3_t dim = {1, 1, 1};
cnrtFunctionType_t ktype = CNRT_FUNC_TYPE_BLOCK;
cnrtMalloc((void **)&d_a, bytes);
cnrtMemcpy(d_a, h_a, bytes, CNRT_MEM_TRANS_DIR_HOST2DEV);
```

## 主机端代码：发射与回收

```c
VecAdd<<<dim, ktype, q>>>(d_c, d_a, d_b);
cnrtQueueSync(q);
cnrtMemcpy(h_c, d_c, bytes, CNRT_MEM_TRANS_DIR_DEV2HOST);
cnrtFree(d_a);  cnrtQueueDestroy(q);
```

发射是异步的 → 没有 `cnrtQueueSync` 就拷回，拿到的是旧数据


## 与 CUDA 的逐项对应

- `cnrtSetDevice` ↔ `cudaSetDevice`
- 队列 ↔ stream；Notifier ↔ event
- `cnrtMalloc` ↔ `cudaMalloc`
- 方向枚举 ↔ `cudaMemcpyHostToDevice`
- 一个实质差别：三尖括号第二个参数
    - CUDA：线程块大小（逻辑划分）
    - 这里：任务调度类型（物理资源需求）

## Notifier 计时

```c
cnrtNotifierCreate(&st);  cnrtNotifierCreate(&et);
cnrtPlaceNotifier(st, q);
Kernel<<<dim, ktype, q>>>(...);
cnrtPlaceNotifier(et, q);
cnrtQueueSync(q);
cnrtNotifierDuration(st, et, &latency);
```

- 轻量任务，不占计算资源，入队按 FIFO
- 单位不同：`Duration` 微秒、`ElapsedTime` 毫秒
- 主机端墙上时间 ≠ 硬件执行时间

## 同步：两个正交的并行维度

- 维度一：**核内的指令流并行**
    - IO 流 / Move 流 / Compute 流 / Scalar 流
    - 不同流水线的指令可并行 → 软件流水的物理基础
- 维度二：**核间并行**
    - Core / Cluster / 全部核
- 各自需要一套原语

## 核内同步原语

- `__sync_io()`：等 IO 流
- `__sync_move()`：等 Move 流
- `__sync_compute()`：等 Compute 流
- `__sync_io_move_compute()`：等三条流
    - 常用在软件流水循环末尾
- `__sync()`：核内所有指令队列

## 「存疑」流水线条数

- 编程模型视角：IO / Move / Compute / Scalar 四条流
- 硬件视角（MLUv3 MLU Core）：三类并行指令队列
    - XFU-PIPE（向量与张量）
    - DMA-PIPE（含 Move-DMA 与 IO-DMA 两流）
    - ALU-PIPE（标量）
- 两者可对上，但分组随代际变化
- 编程时以该架构的语言手册为准

## 核间三级同步

| 原语 | 范围 |
|---|---|
| `__sync` | 一个 Core 内所有指令队列 |
| `__sync_cluster` | 一个 Cluster 内所有核 |
| `__sync_all` | 本次任务的所有核 |

- `__sync_all` 的参与核数由调度类型决定
    - UNION1 → 4 核，UNION2 → 8 核
- 变体：`__sync_all_ipu`、`__sync_all_mpu`

## 与 CUDA 的重要区别

- CUDA：块内 thread 可同步（`__syncthreads`）
    - **块间 thread 无法同步**
- 这里：`__sync_all` 可同步整次 Kernel 的全部核
- 代价：参与者由调度类型静态决定
    - 不能像线程块那样超发、由硬件时间复用
- 屏障的一般权衡见并发与并行编程/可扩展锁与屏障

## 同步的实践原则

- **控制同步范围：让尽可能少的核参与**
    - `__sync_all` 要等最慢的核，负载不均时极贵
    - 依赖只在簇内 → `__sync_cluster`
    - 只是核内两流 → `__sync_io` 等分流同步
- 忘记同步：异步搬移未完成就读 → 读到旧数据
    - 间歇性、随规模与时序变化，极难复现
- 同步点位置不当会让软件流水退化成串行

## 一个经典死锁

```c
if (coreId == 0) {
  ...
  __sync_all();      // 错：只有一部分核到达同步点
}
```

- 同步语句会卡住所有核
- 正确写法：所有核都执行同步，分支只包差异化计算
- 程序挂起时 Ctrl+C 中断，多数就是这个原因

## 异构调试为什么难

- 错误可能在主机端也可能在设备端
- 多个核在跑同一份代码
- 设备端内存不能被主机端调试器直接读
- 回应：语言级断言/输出、专用调试器、剖析工具

## 语言级调试接口

- `__assert(bool flag)`：条件为假中止 Kernel
- `__abort()`：以错误码 −1 退出
- `exit(int status)`：以指定状态码退出
- `printf(...)`：设备侧格式化输出到控制台
    - `%[标志][宽度][.精度][长度]类型`
    - 新增 `%hf` 等半精度格式字符

## 设备侧 printf 的两个陷阱

- 多核同时打印会交错
    - 用 `if (taskId == 0)` 或把 `taskId` 打进格式串
- 大量打印严重改变时序
    - 可能掩盖、也可能制造竞争问题

## CNGDB：准备与启动

```sh
cncc kernel.mlu -o kernel.o --bang-mlu-arch=mtp_372 -g -O0
g++ kernel.o main.cpp -o app -lcnrt -I${MLU_INC} -L${MLU_LIB}
cngdb app                     # 带参数：cngdb --args app a1 a2
```

- 必须 `-g` 且 `-O0`，缺一不可
- 基于 GNU GDB 二次开发，兼容原生命令
- 一次运行同时调主机端 C/C++ 与设备端 BANG C

## CNGDB：常用命令

```
(cn-gdb) break kernel.mlu:45
(cn-gdb) break SplitMiddle
(cn-gdb) break void kernel<int>(int*):37
(cn-gdb) run
(cn-gdb) print a
(cn-gdb) print taskId        # 内建变量无需声明即可打印
(cn-gdb) x/2wd 0x2333
(cn-gdb) backtrace / step / next / continue
```

## 多核调试：焦点

```
(cn-gdb) cngdb info
 device cluster core pc  core state           focus
    0      0      0  85  KERNEL_BREAKPOINT      *
    0      0      1   0  KERNEL_BREAKPOINT
(cn-gdb) cngdb focus cluster 0 core 2
```

- 所有核同一份代码 → 必须明确命令作用于哪个核
- **单步只对当前 focus 的核有效**

## 典型并行调试流程

- UNION1 跑 4 核，核函数用 `taskId` 索引输出位置
- 条件断点：`break file:line if taskId == 3`
- `cngdb info` 确认各核状态
- `cngdb focus` 切过去，`print` 看它私有 NRAM
- 串行递归程序：`break` 入口 + `backtrace` + `display` + `up`

## 工具链其余部分

- CNStudio：VS Code 插件，高亮、补全、调试
- CNPerf
    - `record` → `kernel`：PMU（访存量、带宽、单元利用率）
    - `report`：主机/设备函数耗时、拷贝量
    - `timechart`：`chrome://tracing` 时间线
- `cnmon`：利用率、温度、功耗、显存（≈ `nvidia-smi`）
- 基于它们的调优流程见 7.4

## 软件栈的七层

- 驱动
- 运行时
- 编译器与工具链
- 高性能算子库
- 通信库
- 视觉与编解码库
- 推理引擎与服务
- 框架与生态（+ 监控）

## 栈的实例与对标

| 层 | 寒武纪 | CUDA 生态 |
|---|---|---|
| 驱动 | Driver、CNDrv、CNDev | Driver、Driver API |
| 运行时 | CNRT、CNRTC | Runtime、NVRTC |
| 编译调试 | CNCC、CNAS、CNGDB、CNPerf | nvcc、ptxas、cuda-gdb、Nsight |
| 算子库 | CNNL、CNNL-Extra、MLU-OPS | cuDNN、cuBLAS、CUTLASS |
| 通信 | CNCL | NCCL |
| 视觉编解码 | CNCV、CNCodec3 | NPP、DALI、NVCODEC |
| 推理服务 | MagicMind、CNServing | TensorRT、Triton |

## 算子库是框架的底层支撑

- 训推一体框架之下：CNNL / CNNL-Extra / CNCL / MagicMind
- 视频结构化框架之下：CNCodec / CNCV / MagicMind
- 两条路最后都收敛到同一个运行时接口（CNRT）
- 不是可选加速项，是必需件

## CNNL 覆盖什么

- 常见网络算子：卷积及反向、池化及反向、激活及反向
    - Softmax、BatchNorm/LayerNorm 前后向、Reduce 类
- 矩阵与计算类：矩阵乘、张量四则与逻辑
    - Transpose / Split / Slice / Concat、三角函数
- 循环网络：LSTM、GRU
- 框架常用：Embedding 前后向、NLLLoss 前后向
- 精度 INT8/INT16/FP16/FP32，支持多线程多板卡

## CNNL-Extra：融合算子

- Transformer/BERT：Feed-Forward 融合、Attention 融合、前后处理
- YOLO：后处理算子
- RCAN：模块融合算子
- 并为用户开放自定义算子入口
- **融合算子多少，很大程度决定端到端性能**

## 推理引擎：MagicMind

- 基于 MLIR
- 把 TF/PyTorch/Caffe/ONNX 模型转成统一计算图
- 端到端图优化、代码生成、部署
- 支持 Tensor 形状可变、量化加速
- CNServing：序列化模型 → gRPC 服务
    - 基于 TF Serving 架构，客户端仍用 `tensorflow_serving_api`

## 生态兼容策略

> 在接口上贴合既有事实标准，把差异吃在自己实现里

- CNServing 沿用 TF Serving 客户端 API
- 平台版 vLLM 与社区 vLLM 用法一致
- 平台版 TensorFlow 复用原生 API 与超参
- 代价：实现侧要承担全部语义对齐的工作

## 通信库 CNCL 的抽象

- **通信实体**：通信内存地址空间 + 设备 + 执行队列
- **通信域**（clique）：一组实体的集合，域内唯一 rank
- **通信子**（comm）：通常关联一个设备和它的一个队列
- 流程：定义通信子 → `cnclInitComms` → 选原语 → 按 rank 通信
- 支持 PCIe、MLU-Link、MLU-Link over RoCE、RoCE、IB、Sockets
- 按拓扑自动选通信算法与传输路径

## 一个容易踩的坑

- **通信原语正确返回 ≠ 通信完成**
- 取决于接口是同步语义还是异步语义
- 与队列的异步性是同一类问题

## 为什么需要视觉与编解码库

- 真实流水线：解码 → 缩放 → 色彩转换 → 归一化 → 推理 → 后处理
- 只有推理在加速器上 → 整条流水线被 CPU 卡住
- CNCodec：硬件视频/图像编解码，接口融合
- CNCV：加速器上的 2D 图像库，接口类似 OpenCV

## CNCV 的命名约定

`cncv<operation>_<key_description>_<version_description>`

- batch 描述：`Basic`（单 batch）/ 空（多 batch 不可变）/ `Advanced`（可变）
- ROI 描述：是否支持 ROI
- plane 数目：`Pn`
- 例：`cncvResizeConvert_AdvancedROI`
- 例：`cncvRgbxToYuv_BasicROIP2`

## CNCV 的算法与融合

- 算术逻辑、数据交换与初始化、颜色模型与采样格式转换
- 二值化、形态学、几何变换、滤波
- Fusions：`resize_convert`、`crop_mirror_normalize`、`adjust_*`
- **融合算子的名字就是预处理流水线的名字**
    - 省掉的正是中间结果的来回搬运
- 单算子编程流程与计算核函数同构

## CNStream

- 插件化、流水线化的视频结构化开发框架
- 预处理插件 / AI 运算插件 / 后处理插件
- 底层：CNCV、CNCodec、MagicMind、CNRT
- 用户开发自定义模块再互相连接
- 更上层的框架与大模型栈见深度学习框架相关小节

## 模型移植：路径一（逐行改写）

```python
import torch_mlu
torch_mlu.core.set_device(0)
model.to('mlu').train()
images = images.to('mlu', non_blocking=True)
criterion.mlu()
```

前提：**后端接口语义与 CPU、GPU 保持一致**

## 自动回退：救命也是陷阱

- 后端暂不支持的算子（已注册）可自动切到 CPU 执行
- 移植期的救命功能：一个缺失算子不至于卡死整个模型
- 但每次回退 = 一次设备↔主机拷贝 + 一次同步
- 性能分析时要先确认有没有在回退

## 模型移植：路径二（自动转换）

```sh
python torch_gpu2mlu.py -i src     # 生成 src_mlu/
```

- 机械替换设备字符串、API 名、扩展模块导入
- 生成新目录而非原地改 → 便于与原版 diff
- 小模型/规整开源仓库：常可一键转换即跑
- 大模型：先装平台适配版 `accelerate`/`transformers`/`vLLM`

## 真正耗时的是精度对齐

- FP16 下溢与舍入
- 算子级精度差异
- 混合精度名单策略不一致
- 判据：精度与性能双达标

## FP16 的两个数值问题

- 梯度 × 学习率太小 → 下溢（$10^{-24}$ 量级归零）
- 梯度与参数相加出现舍入误差
    - FP16 下 $10^{-3} + 1$ 可能仍得 $1$
- 三件套
    - Loss Scale：放大 loss，更新前缩回
    - FP32 参数备份：前后向 FP16，更新用 FP32 副本
    - 精度累加：FP16 相乘、FP32 累加、转回 FP16 存储

## 定位算子级精度问题

```sh
# 强制可疑算子以 FP32 运行
export TF_MLU_KERNEL_DENY_LIST="Conv2D;Concat"
# 逐层 dump 与 CPU/GPU 对比
export TF_MLU_DUMP_TENSOR="cpuout,mluout"
export TF_MLU_DUMP_TENSOR_FORMAT="summary"
```

方法论：**先固定随机性，再逐层二分**

## 混合精度的四类名单

| 名单 | 含义 | 例 |
|---|---|---|
| Allow | FP16 安全，强制 FP16 | MatMul、Conv2D |
| Deny | FP16 不安全，要 FP32 | Softmax、Sum、Exp |
| Infer | 两者皆可，由上游决定 | AvgPool、Add、Mul |
| Clear | 不改变数值的形状类 | Concat、Transpose |

DFS 遍历染色 → 定 Infer/Clear 归属 → 插 cast 节点

## 移植完成的判据

- ResNet50 / ImageNet2012 训练
- GPU：top1 0.7601、top5 0.9296
- 目标加速器：top1 0.7610、top5 0.9292
- 同 epoch 下 loss 曲线与 top1/top5 都对齐
- 这才叫移植完成

## `<<<>>>` 底下是什么

用一个结构简单、文档公开的系统看清楚

- 主机：POWER8，加速器：FPGA 上的 PULP 集群
- 抽象层：CAPI（coherent accelerator processor interface）
- 主机侧 `libcxl`，加速器侧 IBM 提供的 PSL 硬核

## CAPI 的五条通道

- J：job（复位、工作描述符）
- C：command（读写请求、缓存控制、中断）
- B：buffer（读写数据）
- R：response
- MM：MMIO 侧信道（配置与寄存器读写）
- **不对称**：加速器可全访问主机用户内存
    - 主机只能通过 MM 访问少数寄存器
    - → 协议必须由加速器主动"取"

## 问题一：代码怎么进加速器

- 所有核启动时从同一个内部地址取指
- 核不能直接从主机内存执行代码
- 不希望把每个 kernel 编进比特流（改一行要重综合）
- 解法：两级引导
    - 比特流里固化一个 ROM 中的 bootloader
    - 每次卸载把二进制随描述符送过去

## 问题二：只能传一个 64 位指针

```c
struct wed {
  uint64_t num_words;
  float   *input;
  float   *output;
  uint64_t done;     // 加速器写它（或发中断）通告完成
};
```

- memcpy 至少要源、目的、长度三个参数
- 解法：**工作描述符**（work element descriptor）
- 加速器第一件事：把 WED 自己 DMA 搬进便笺

## 卸载 ELF 的完整流程

1. 主机把 ELF 读入内存
2. 解析 ehdr 与 phdr，得到所有需加载的段
3. 填段表（源地址、目的地址、源大小、目的大小），构造 WED
4. WED 作为 job 送入 WED FIFO（中断唤醒加速器）
5. 只有 cluster 0 core 0 活跃，DMA 搬 WED、再搬段表
6. 逐段分块：DMA 进便笺缓冲区 → DMA 写到目的地址
7. 全部就位后所有核跳到入口执行

## liboprecomp：封装后的样子

```c
opc_kernel_new();  opc_kernel_load_file(knl, elf_path);
opc_dev_new();     opc_dev_open_any(dev);
opc_dev_launch(dev, knl, &wed, NULL);
opc_dev_wait_all(dev);
opc_dev_free(dev); opc_kernel_free(knl);
```

形式上与 `cnrtSetDevice` + `cnrtInvokeKernel` + `cnrtQueueSync` 几乎一样

## 三条普适结论

- Kernel 启动的本质
    - 主机在共享内存备好描述符
    - 加速器把代码与数据 DMA 进本地存储后跳转
- 地址空间割裂是硬约束
    - 32 位核不能直接访问主机 64 位空间
    - 互连扩到 49 位、最高位选主机或本地、DMA 扩到 64 位
    - 核仍只能操作 TCDM → **必须先 DMA 再算**
- 完成通知需要显式协议（写字段或中断）

## 回到前面的约束

- PULP：核只能操作 TCDM
- MLU：张量指令只能吃 NRAM 上的数据
- 同一个约束的不同表现
- DMA 能做非阻塞拷贝
    - 双缓冲的基础
    - 也是必须显式 `plp_dma_wait` 的原因

## 为什么专用架构更难用

- 流行归因："生态投入不够"
- 更准确：架构与编程模型的耦合
- 反直觉判断
    - **CUDA 的成功不在于暴露了多少硬件细节**
    - **而在于用 SIMT 掩盖了流水编排**

## 自由的代价

- 英伟达为维护 CUDA 生态对 SIMT 做过取舍
    - 保留 SM / Warp / Thread 分层概念
    - 近几年架构不大改，维护抽象稳定与易用
- DSA 指令与设计更激进
    - 不是软件体系做得好
    - 而是一开始没太考虑编程体系，没承担架构约束
- 这个"自由"后来由用户支付

## 差距一：流水编排

- 最大瓶颈是访存与控制流
    - CPU：分支预测、超前执行、缓存、预取
    - SIMD：依赖 CPU 自身乱序、投机、缓存、预取
    - GPU：多线程交错执行
- DSA 裸接口：每核一线程，串行发指令
    - 分发到不同流水线，正确性部分靠软件同步
- 关键：**开发者与编译器只有静态信息**
    - Warp Scheduler 用的是运行时信息

## 差距二：SIMT 前端

- 线程块隐式分成 Warp，Warp 内访存与计算交错
- Warp0 阻塞就切 Warp1 → 流水阻塞被隐式掩盖
- 开发者什么都不做就有不错性能
- DSA 也可引入 Warp Scheduler
    - 代价是前端硬件开销
    - 收益是把"写多线程"这个简单接口给用户
- 公平地说：CUDA 并未解决 DSA 指令掩盖

## 差距三：分支容忍

- SPMD 对分支与控制流的高容忍度支撑易用性
- GPU：线程可走不同控制流路径
    - 代价：Warp 内分叉 → 分支执行冲突，时耗增加
    - 所以也不推荐写大量 if/else
- 动态 Warp 合并/重组：把执行相同指令的线程重组
- SIMD 上的替代：predicate/mask、gather/scatter、访存合并
    - 线程数有限时性能提升可能是难题

## 差距四：主从交互

- CUDA 的 host/device C++ 交互与硬件架构关系不大
- 也就是说：**可以被直接借鉴，而且确实被借鉴了**
    - BANG C 在这一层明确参考 CUDA Runtime
- 解释了一个现象
    - 各家主机侧 API 都很像 CUDA
    - 设备侧语言差异巨大（与硬件执行模型强耦合）

## 用户分层看易用性

- 初阶：掌握并行编程 + 了解 SIMT
    - 拿到并行指令、流水掩盖、并行计算三部分性能
    - 随手写个算子就比 CPU 快 5~10 倍
- 中阶：用切块 Tiling、流水 Pipeline 拿更多收益
- 高阶：bank 冲突、精细流水、精细指令、极致切块
- 关键差别在初阶：**DSA 上拿不到"随手就有"的性能**

## 代价的量化

长度 1000 万的单精度向量加，同一块卡

| 实现 | 硬件时间 | 访存效率 | 计算效率 |
|---|---|---|---|
| 标量 | 8.0×10⁶ μs | 4.9×10⁻⁵ | 1×10⁻⁶ |
| 向量 | 4452 μs | 0.088 | 0.0022 |
| 流水 | 4283 μs | 0.091 | 0.0023 |
| 多核 | 450 μs | 0.868 | 0.0217 |

## 这组数字说明什么

- 朴素正确实现 → 调优实现：约 1.7 万倍
- 仅"标量循环换向量指令"一步就三个数量级
- CUDA 上初阶与调优写法通常只差几倍到几十倍
- 这就是"初始性能"差异的真实量级
- 注：向量加本身访存受限，计算效率低是算法特性
    - 完整瓶颈分析方法见 7.4

## 出路：架构层面

- 从硬件设计解决 SIMD 数据通路的流水编排
- 实现架构层面的隐式流水编排机制
- 提出形式上与 SPMD 无关、易用性堪比 CUDA 的模式是可能的
- 但反过来
    - 核心问题没解决，形式上像 CUDA 也仍然难用
    - 开发者很难获得足够好的初始性能
- **换皮不解决问题**

## 出路：生态层面

- 建立开放的软硬件架构，联合其他 DSA 对抗 CUDA 生态
- 明确面向不同层级开发者的易用性与开发形态
    - 初阶：开箱可用的算子库与框架集成
    - 中阶：可控的切块与流水原语
    - 高阶：能摸到微架构的底层接口
- 三者分别设计，不要指望一套接口通吃

## 小结

- 抽象硬件模型：五层递归 + 层次化存储，参数化换代不改码
- 三大鸿沟决定了语言必须有张量语义、地址空间、同步原语
- 分离编译 + fatbin：一份源码、多代二进制
- 任务规模（逻辑）与调度类型（物理）正交，队列定顺序
- 同步有两个正交维度：核内分流、核间三级
- 软件栈七层，算子库与融合算子决定端到端性能
- 差距的根源是静态流水编排，不是生态投入多少
- 昇腾的回答见小节 4；算子调优见 7.4
