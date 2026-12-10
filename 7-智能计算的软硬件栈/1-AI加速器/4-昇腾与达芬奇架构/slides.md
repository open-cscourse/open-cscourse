# 昇腾与达芬奇架构

## 本小节的定位

- 前三小节：抽象 DLP 的原理、运算与存储、编程模型
- 本小节：落到一条真实国产产品线——昇腾 + 达芬奇
- 主线实例仍是寒武纪 MLU，昇腾在此作对照实现
- 压缩处理：只给骨架结论与可核对的数字

## 昇腾产品形态与两种工作模式

- 推理侧：Atlas 200/300/500 模块、推理卡、小站、开发套件
- 训练侧：Atlas 300T 卡、800 训练服务器、900 PoD；训练产品也能跑推理
- PCIe 工作模式决定编程方式：
    - RC（主模式）：业务跑在芯片自带 CPU，可外挂摄像头 / I2C 外设
    - EP（从模式）：Host 下发任务，板卡作 Device
- EP 是数据中心标准形态，也是 Device/Stream 模型成立的前提

## 全栈软件分层

- 驱动与固件（HDK）
- CANN：编译器、算子库、Runtime、MindStudio
- 框架：MindSpore / PyTorch / TensorFlow / Jittor
- 应用使能 MindX：MindX DL、MindX Edge、ModelZoo、行业 SDK
- 理念：模块化、层间独立演进、端边云统一架构

## 一颗昇腾 SoC 的组成

- 控制 CPU + AI CPU（同一批 ARM 核，核数由软件动态分配）
- AI Core（达芬奇架构）——算力主体
- 多层级片上 Cache / Buffer
- DVPP：视频与 JPEG/PNG 编解码、缩放裁剪、色域转换
- 任务调度器 TS：只给 AI Core / AI CPU 派活
- CHI 协议片上环形总线，保证共享与一致性
- 主存：边缘 LPDDR4，云端 HBM

## 代际演进的三条线

- 矩阵形状随 batch 走
    - 910：$16\times16\times16$ = 4096 次 FP16 乘累加/周期
    - 310：batch=1 使 $M=\text{batch}\times H_{out}\times W_{out}$ 很小 → $m{=}4,n{=}16,k{=}16$
- 封装与互连随规模走
    - 910：6 个 die（计算 / IO / 4×HBM，约 1.2 TB/s）+ 100G RoCE v2 网卡
    - 910C：双 die MCM（动因见“芯粒与三维集成”）
- 核的分工随算子走
    - 耦合 → 分离架构；910B = 20 AIC + 40 AIV
    - 950：AIV 上新增 SIMT 通路〔课程资料，待核对〕

## AI Core：三条流水线加 MTE

- DSA：既不是通用核，也不是单算法 ASIC
- Cube（矩阵）：GEMM / 卷积，FP16 / INT8 / INT4
- Vector（向量）：逐元素、归约、激活、池化；兼作 Cube → 输出缓冲的桥
- Scalar（标量）：微型 CPU，循环 / 分支 / 地址；复杂标量交给 AI CPU
- MTE（存储转换）：Img2Col、补零、转置、解压缩固化进硬件
    - 随路指令：搬运的同时完成转换，省时间也省指令
    - 代价：源数据必须先落在输入缓冲区
- 三条流水线独立、并行

## Cube 的算力与分块

- 一条指令完成两个 $16\times16$ 矩阵相乘（$16^3$ → Cube 之名）
- $16^3 = 4096$ 次 FP16 乘加；INT8 为 8192
- 256 个子电路，每个 16 乘 + 15 加，产出结果矩阵的一个元素
- 后接累加器：$\mathbf{C}=\mathbf{A}\times\mathbf{B}+\mathbf{C}$，次数软件控制，卷积加偏置走此路
- 大矩阵必须分块并按规定排布
    - 左“大 Z 小 z”，右“大 Z 小 N”，结果“大 N 小 Z”

## 存储通路：多进单出，容量可测

- 层次：GM → L2 → L1 → L0A/L0B → Cube → L0C → UB → GM
- 多进：外部数据可直接流入 Cube、输入缓冲或输出缓冲
- 单出：所有离核数据必须经输出缓冲区，无输入→输出直通路径
- 在 910C 上故意超限编译，报错区分两种缓冲：
    - `cc` = L0C，128 KB，限制 $BM\cdot BN\cdot 4$
    - `cbuf` = L1，512 KB，限制 $(BM+BN)\cdot BK\cdot 4$
- 默认双缓冲 → L1 实际预算仅 256 KB；三维按 16 对齐
- 两条约束互相独立，最优分块往往不是正方形

## 控制单元与事件同步

- 指令缓存预取 → 标量队列顺序译码、配地址与参数
- 指令发射模块按类型分发：矩阵 / 向量 / 存储转换三条队列
- 队列内 FIFO，队列间并行
- 跨流水线依赖由事件同步模块解决，**完全由软件控制**
    - 程序员插入同步符指定时序
    - 写对可全程无阻塞流水，写错直接表现为性能塌陷
- 系统控制模块：接 TS 配置、管“任务块”、中断与状态上报
- 流水线范式见“算子与核函数优化／流水线范式与算子开发流程”

## CANN 的五层

- 昇腾计算语言 AscendCL：Device/Context/Stream、内存、模型与算子、图
- 计算服务层：算子库 AOL、调优引擎 AOE、框架适配器
- 计算编译层：图编译器（融合 / 切分 / 内存复用 / Task 生成）+ TBE
- 计算执行层：Runtime、图执行器、DVPP/AIPP、HCCL
- 计算基础层：SVM、设备虚拟化、HDC、驱动、维测

## 与英伟达栈的对照

| 昇腾 | 英伟达 |
|---|---|
| 驱动 / 固件（`npu-smi`） | 驱动（`nvidia-smi`） |
| CANN Toolkit | CUDA Toolkit + cuDNN + NCCL |
| Ascend C | CUDA C++ |
| HCCL | NCCL |
| `torch_npu` 插件 | 内建于 PyTorch |

- 迁移改动主要是 `'cuda'` → `'npu'` 加一次 `import torch_npu`

## AscendCL 的资源模型

- **Device**：一块硬件，多 Device 内存不共享；引用计数（SetDevice +1 / Reset −1）
- **Context**：容器，管 Stream/Event/内存；不同 Context 完全隔离、无法互相同步
    - 默认 Context 隐式创建且不能销毁；推荐显式创建
    - 进程内共享，`aclrtSetCurrentContext` 切换
- **Stream**：Device 上的执行流，流内保序、流间并行；默认 Stream 传 NULL
- **Task/Kernel**：Device 上真正的执行体；跨流依赖用 Event

## 多 Stream 的反直觉经验与应用骨架

- 多 Stream 不一定更快：争抢同一执行部件时可能慢于单 Stream
    - 建议按执行引擎（AI Core / AI CPU / Vector Core）划分 Stream
- 单线程多 Stream 一般略优于多线程多 Stream（少了 OS 线程调度）
- 骨架：`aclInit` → 申请 Device/Context/Stream → 加载 `.om`
- →（可选 DVPP / AIPP）→ 执行模型 → （可选后处理）→ 卸载
- → 逆序释放 Stream/Context/Device → `aclFinalize`
- 单算子调用可替换中间的模型部分
