# AI 编译器的动机、多层表示与编译基础

当一个大语言模型解码层依次执行线性投影、偏置相加、门控激活与均方根归一化这一串复合运算时，单纯依靠深度学习框架按拓扑顺序逐个调用预编译函数（7.2.1）会立刻撞上严峻的访存性能悬崖。尽管 7.1 介绍的图形处理器（graphics processing unit，简称 GPU）、脉动阵列张量处理器（tensor processing unit，简称 TPU）以及达芬奇架构神经网络处理器（neural processing unit，简称 NPU）拥有极高的专用矩阵峰值算力，逐算子独立启动却迫使每一步基础运算都从片外高带宽内存（high-bandwidth memory，简称 HBM，指与计算裸片封装在一起的宽位总线大容量片外显存，见 5.2.3 与 7.1.2）读入张量，算完后再把庞大的中间激活完整写回片外 HBM。成倍膨胀的片外显存往返流量令计算核心长期处于等待状态；与此同时，前端模型算法持续涌现的新算子变体与后端层出不穷的异构加速芯片相互交织，使人工开发底层算子适配库的工程规模呈乘法级膨胀。

承接 7.2.3 经追踪或字节码分析捕获的计算图，智能计算软件栈必须在深度学习框架与传统通用编译器之间引入专门的 AI 编译器。沿用 7.2.1 的术语口径，下文将计算图中的高层张量数学运算称为“算子”（operator），将发射到加速卡并行阵列上运行的底层设备程序称为“核函数”（kernel），并将运行前端框架与编译管线的通用中央处理器（central processing unit，简称 CPU）端称为“主机”（host）。置于现代大模型系统的全局视野中，系统优化自上而下横跨四个紧密衔接的频段。第一频段处理跨请求批次组织、连续批处理与键值缓存调度（由第 8 章推理系统负责）；第二频段处理单次前向或反向计算内部的图捕获、动态形状表示、图级等价改写与内存规划（由 7.2.3 交接并构成 7.3 上半程主体）；第三频段深入注意力机制与矩阵乘等核心复合算子的内部并行切分算法（由 7.4 展开）；第四频段直面片上异步数据搬运、专用矩阵硬件指令映射与机器码生成（由 7.3.5、7.4 与 5.3 协同覆盖）。

## 算子与硬件的组合爆炸及编译范式差异

在 7.2.1 的算子分派机制下，框架最直接的执行方式是为每种算子绑定芯片厂商手写调优的算子库，例如在英伟达 GPU 上调用 cuBLAS 与 cuDNN，在通用 CPU 上调用 oneDNN，在昇腾达芬奇 NPU 上调用异构计算架构 CANN 的算子库。深度学习早期网络主要由卷积、全连接、批归一化与池化等十余种规整算子串联而成，算力也集中在少数几款 GPU 上，依靠厂商打磨固定算子库即可获得较高利用率。

随着模型架构与异构硬件两端同步扩张，手工算子库两两对接很快陷入维护与性能双重困境。在前端一侧，PyTorch、JAX、TensorFlow 与昇思 MindSpore 等生态各自包含数百至上千个原生算子接口，算法社区还在不断组合出旋转位置编码（rotary position embedding，简称 RoPE，通过复平面旋转注入相对位置信息的编码算子，见 6.2.1）、门控线性单元变体（Swish-gated linear unit，简称 SwiGLU，将双路线性投影与非线性门控逐元素相乘的前馈算子，见 6.2.3）、分组查询注意力（grouped-query attention，简称 GQA，令多个查询头共享同一组键值头以降低访存的注意力结构，见 6.2.1）及子字节分组反量化（6.3.1）等新型复合运算。在后端一侧，云端与边缘涌现出多代际 GPU、脉动阵列 TPU、向量与立方体双核 NPU 以及端侧异构片上系统（system on chip，简称 SoC）。

设前端共有 $M$ 套框架或算子集、每套平均含 $K$ 个高层算子变体，后端需支持 $N$ 款异构芯片。两两手工直连需要开发并维护约 $M \times K \times N$ 套底层核函数；一旦遇到算子库未收录的新型复合子图，框架只能退回逐算子启动路径，迫使中间张量在每两个基础算子之间往返读写片外 HBM。引入 AI 编译器与共享多层中间表示（intermediate representation，简称 IR，指编译器在源程序与目标机器码之间构造的内部结构化程序表示）正是为了在前后端之间建立解耦漏斗，两种路线的拓扑对比如图所示。

![两两手工适配算子库需维护乘法级路径且受制于片外访存往返，共享多层中间表示漏斗将前后端适配复杂度收敛至加法级并复用跨算子融合遍。](fig/mn_funnel.svg){width=92%}

在共享编译漏斗中，$M$ 套前端各自将高层算子拆解归一为紧凑的核心中间原语集，$N$ 款硬件后端只需将该核心原语集及融合后的循环块映射为目标机器指令。跨生态适配规模由此从 $O(M \times N)$ 压缩至 $O(M + N)$，且中间层实现的代数化简与跨算子融合编译遍（compiler pass，指编译器对中间表示做一轮静态分析或等价改写的独立处理阶段）可被所有前后端复用。下面的 `adaptation_engineering_cost` 函数定量对比了两种路线的映射条目数，如下所示。

```python
def adaptation_engineering_cost(num_frontends, ops_per_frontend, num_backends, core_ir_ops=32):
    """定量对比两两手工适配算子库与共享中间表示漏斗的适配开发工作量。"""
    total_frontend_ops = num_frontends * ops_per_frontend
    pairwise_kernels = total_frontend_ops * num_backends
    shared_ir_mappings = total_frontend_ops + core_ir_ops * num_backends
    saving_ratio = pairwise_kernels / shared_ir_mappings
    return {
        "pairwise_kernels": pairwise_kernels,
        "shared_ir_mappings": shared_ir_mappings,
        "saving_ratio": round(saving_ratio, 2),
    }
```

以 4 类前端各含 120 个高层算子、对接 6 款异构芯片、核心原语收敛为 32 个为例，两两手工适配需维护 $4 \times 120 \times 6 = 2880$ 项核函数实现，而共享中间表示漏斗仅需 $480 + 192 = 672$ 项拆解与后端映射条目，维护规模缩减至四分之一以下（约 $4.29$ 倍缩减）。

落地生产时，AI 编译器的系统约束因训练与推理两类场景而明显分化。训练编译须联合处理前向图与 7.2.2 派生的反向梯度图，大批前向激活必须留存显存供反向传播消费，或由编译器插入重计算检查点以算力换显存；同时训练对梯度累加数值精度与实验期编译速度（秒级至分钟级）要求严格，且须与多卡集合通信（8.1.2）紧密重叠。推理编译则面向固定权重与纯前向图，无需留存反向激活，可激进复用中间缓冲区、离线预重排权重布局以贴合芯片寄存器通道，并结合 FP8、INT8、INT4 低比特量化（6.3.1）压缩片外访存；部署上常需剥离 Python 解释器与训练框架依赖，产出轻量独立运行库以保障低尾延迟与高吞吐。

回顾十余年演进，AI 编译器经历了三个阶段。第一阶段（约 2015 至 2017 年）以 Theano、XLA 初版及借鉴 Halide 调度分离思想的早期张量工具为代表，验证了自动逐元素融合削减显存带宽的收益。第二阶段（约 2018 至 2021 年）以 Apache TVM[^731-tvm-osdi]、MLIR、Glow 与 TensorRT 为代表，确立了图与循环分层治理架构及代价模型自动调优。第三阶段（2022 年至今）面对大模型动态编排与变长输入，以 PyTorch 2（`torch.compile` 配合 TorchInductor）[^731-pytorch2]和 Triton 为代表的新一代编译栈改为按需捕获局部热点子图、用符号形状规避重编译，形成自生成融合核函数与顶尖手写注意力及矩阵乘库协同的格局。

[^731-tvm-osdi]: Tianqi Chen、Thierry Moreau、Ziheng Jiang 等人在 OSDI 2018 论文《TVM: An Automated End-to-End Optimizing Compiler for Deep Learning》中提出了结合高层图重写、计算与调度分离的循环变换、硬件张量化映射与机器学习代价模型自动调优的端到端编译架构。

[^731-pytorch2]: Jason Ansel 等人在 ASPLOS 2024 论文《PyTorch 2: Faster Machine Learning Through Dynamic Python Bytecode Transformation and Graph Compilation》中阐述了字节码图捕获与循环级后端如何实现兼顾 Python 动态性的原位即时图算编译。

第 2 章（2.4.1 至 2.4.3）介绍的 GCC 与 Clang/LLVM 积淀深厚，但系统设计者无法直接把模型转写为 C++ 多重指针循环交给 LLVM 完成全部优化，原因在于两类编译器存在三项本质差异。

第一项差异是控制流复杂度与数据流规整性的反差。传统编译器面向标量控制流密集型源码，含复杂条件跳转、递归与任意堆指针，以控制流图（control-flow graph，简称 CFG，以无跳转基本块为节点、分支跳转为有向边的程序表示）和标量静态单赋值（static single assignment，简称 SSA，每个内部变量仅赋值一次以显式追踪定义使用链的表示，见 2.4.2）为核心；因静态指针别名分析（alias analysis，判定两个指针运行期是否可能指向重叠内存的分析）理论上不可判定，传统编译器跨大循环合并或重排极为保守。AI 编译器则面向以张量为边的有向无环图（directed acyclic graph，简称 DAG，无闭合环路的有向依赖图），算子具备无副作用的明确线性代数语义，形状与缓冲区边界显式已知，可安全实施全图重写与跨算子融合。

第二项差异是存储层次管理与片外带宽墙压力。CPU 多级缓存（3.3.1）由硬件透明替换，传统编译器主要优化标量寄存器分配与最内层循环的单指令多数据（single instruction, multiple data，简称 SIMD，单条指令对向量寄存器内多个同类型元素并行执行同一运算的机制，见 2.3.5 与 3.2.6）短向量化。AI 加速卡算力增速远超片外 HBM 带宽增速，且配备须由软件显式编排直接内存访问（direct memory access，简称 DMA，无需计算核心逐字干预即可在片外显存与片上存储间异步批量搬运数据的引擎，见 3.5.2）的片上高速暂存器，其底层为静态随机存取存储器（static random-access memory，简称 SRAM，低延迟但容量受限的片上存储电路）。AI 编译器必须统筹片上 SRAM 分块驻留融合与片外 HBM 静态内存池复用（7.3.3）。

第三项差异是核心执行单元的指令粒度。传统后端面向一维标量或 128 至 512 位短向量指令；现代 AI 加速器则依赖二维或三维粗粒度专用矩阵指令，如 GPU 张量核心单条指令完成 $16 \times 16 \times 16$ 乃至更大矩阵乘累加（5.3.3），达芬奇立方体单元（7.1.4）与 TPU 矩阵乘法单元（7.1.5）更直接以整块二维分片为操作数并严格约束寄存器交错排布。将多重循环切分重排并整体替换为专用矩阵硬件原语的张量化（tensorization，7.3.5）超出了传统标量后端职责。两类编译器的特征对比汇总于下表，而在最底层的标量地址化简、常规寄存器分配与机器码生成环节，AI 编译器仍与 LLVM 后端紧密上下游协作。

| 对比维度 | 传统通用编译器（如 GCC 与 Clang/LLVM） | 现代 AI 编译器（如 TVM、XLA 与 TorchInductor） |
| --- | --- | --- |
| 程序结构与别名 | 标量控制流密集，复杂分支与难判定指针别名 | 高维规则张量数据流，形状边界显式已知且无副作用 |
| 存储管理重心 | 依托硬件透明多级缓存，分配标量与短向量寄存器 | 直面片外 HBM 带宽墙，显式编排片上 SRAM 驻留与显存池复用 |
| 硬件指令粒度 | 一维标量算术单元与一维短向量（SIMD）流水线 | 二维或三维粗粒度专用矩阵单元（张量化）与独立异步 DMA |
| 寻优决策方式 | 依赖内置确定性启发式规则，保障极快编译速度 | 结合确定性代数规则与面向芯片实测或代价模型的自动搜索 |

## 单一表示的语义断层与多层中间表示架构

界定优化职责后，核心架构抉择在于采用何种中间表示贯通从计算图到机器码的转换。审视仅靠单一层级中间表示的两类朴素方案，可以清晰看到跨层编译的语义断层。

若一步到位下降至单一低层中间表示，拿到 7.2.3 的计算图便把所有算子彻底展开为扁平 LLVM IR 基本块与标量指针读写指令，高层张量代数结构会瞬间丢失。一段 $Y = \text{ReLU}(X W + b)$ 子图一旦打散为上千条三重循环地址算术、标量乘加与跳转指令，编译器便很难再从中逆向恢复张量语义去消除互逆转置、做全图峰值显存池规划，或拼装出满足张量核心寄存器排布约束的二维矩阵指令。反之，若全程停留在单一高层黑盒图中间表示，算子节点内部完全没有循环迭代轴、分块步长、双缓冲流水及硬件线程坐标的表达空间，既无法由内层访存步长倒推最优权重布局，也无法为新融合子图生成设备核函数。

中间表示的抽象粒度决定了哪些优化决策能够被联合表达。为兼顾全图代数视野与底层微架构控制力，现代 AI 编译器普遍采用多层中间表示渐进下降（progressive multi-level IR lowering，将高层程序沿多个抽象层级分步改写并逐级贴近硬件指令的编译架构）。结合智能计算系统四频段模型，AI 编译器沿四个中间表示层级逐级下降的脉络如图所示，这四个层级也构成了 7.3.2 至 7.3.5 的展开主线。

![智能计算软件栈横跨从跨请求调度到底层指令的四个优化频段，AI 编译器在其中沿图级、张量程序级、块与线程级直至硬件指令级逐层渐进下降。](fig/four_bands_layers.svg){width=92%}

第一层是图级中间表示（graph-level IR，对应 7.3.2 与 7.3.3）。程序表示为以带形状和类型标注的张量为有向边、以高层算子或子图区域为节点的有向无环数据流图，显式暴露生产者与消费者拓扑依赖而隐藏内部多重循环。编译器在此处理动态符号形状推导，执行常量折叠、死代码消除、代数简化与模式匹配子图替换（7.3.2），再依据下层循环迭代特征划定算子融合边界，并对必须写回片外 HBM 的中间张量执行基于生命周期区间的静态内存复用规划（7.3.3）。

第二层是张量程序级中间表示（tensor program / loop-level IR，对应 7.3.4）。每个独立算子或融合子图在此下降为显式摊开多维嵌套循环轴、仿射下标表达式与多级缓冲区读写的张量程序（如 TVM TensorIR 或 MLIR 的 `linalg` 与 `affine` 方言）。编译器遵循计算数学定义与循环执行调度分离的原则，施加循环分块、轴重排、计算内联位置移动、并行绑定与向量化原语，借助多面体几何模型校验读写数据依赖合法性，并利用机器学习代价模型自动搜索分块调度参数。

第三层是块与线程级中间表示（block and thread-level IR，对应 7.3.5 前中段）。分块循环在此对齐具体加速卡的并行层级与片上存储微架构（如 Triton 的块级中间表示 TTIR 与显式编码设备内存布局的 TTGIR）。编译器显式处理线程块与线程束坐标映射，编码消除共享内存存储体冲突（5.3.2）的交错数据布局并消去冗余布局转换，编排从片外 HBM 到片上 SRAM 的多级异步 DMA 流水与同步屏障，并将最内层规则矩阵小块张量化为张量核心或立方体硬件原语。

第四层是目标硬件指令级中间表示（target hardware instruction-level IR，对应 7.3.5 后半段）。经过硬件特化的块与线程级程序最终下降至 LLVM IR、英伟达并行线程执行指令集（Parallel Thread Execution，简称 PTX，面向 GPU 底层驱动即时汇编器的虚拟指令集架构）或各芯片厂商底层指令集，完成标量地址算术优化、物理寄存器分配与指令重排，输出可直接加载运行的设备二进制核函数。

## MLIR 多层方言基础设施与渐进式下降

多层架构在早期工程落地时曾引发严重的重复建设负担。若图级 IR、循环级 IR 与硬件级 IR 各自采用互不相通的数据结构独立开发，团队就必须为每一层重复编写解析打印器、类型校验器、支配树分析、死代码消除遍与源码位置追踪，且每相邻两层之间的转换都会退化为脆弱的跨对象树一次性全量硬编码翻译。

为消除多层编译基础设施的碎片化成本，Chris Lattner 等人提出了多级中间表示（Multi-Level Intermediate Representation，简称 MLIR，支持在同一编译框架内模块化定义多套领域方言并实施渐进转换的编译器基础设施）并合入 LLVM 主干[^731-mlir-origin]。区别于绑定单一前端与特定加速卡的专用端到端编译器，MLIR 定位为一套供各芯片与编译团队快速构建、组合并渐进转换多层领域中间表示的通用底座，现已支撑起 OpenXLA/StableHLO、Triton、Mojo/MAX 及众多专用 AI 芯片编译栈。隐去底层 C++ 注册语法，MLIR 的核心架构建立在四项机制之上。

[^731-mlir-origin]: Chris Lattner、Mehdi Amini、Uday Bondhugula 等人在 CGO 2021 论文《MLIR: Scaling Compiler Infrastructure for Domain Specific Computation》中系统阐述了 MLIR 架构，通过可递归嵌套区域的统一操作结构与模块化方言机制，把 LLVM 单一标量层级的 SSA 底座推广为可同时承载数据流图、多面体循环与异构硬件指令的多层骨架。

第一项机制是万物皆操作的统一递归数据结构。传统 LLVM IR 固化了“模块、函数、基本块、指令”四级结构，普通指令内部无法嵌套子基本块；MLIR 则用单一核心单元 `Operation` 统一承载从顶层模块、函数、神经网络层、结构化 `for` 循环到底层单条算术指令的全部程序概念，其组成结构如图所示。

![MLIR 用包含操作数、编译期属性、输出结果及可递归嵌套区域的统一操作结构承载从高层子图、结构化循环到底层算术指令的全部程序概念。](fig/mlir_op_structure.svg){width=88%}

每个 `Operation` 由接收上游 SSA 数据边的操作数（`Operands`）、存放编译期静态元数据的属性（`Attributes`，如步长、填充或布局标签）、带类型的 SSA 输出结果（`Results`）以及可选的嵌套区域（`Regions`，内含由子操作组成的基本块 `Block`）构成。由于操作可递归嵌套区域，图级分支或结构化 `scf.for` 循环本身就是一个包裹着循环体子区域的外层 `Operation`，无需在高层优化时过早打散为无结构跳转标签，且所有层级天然共享同一套 SSA 使用链遍历、死代码消除、打印与调试追踪设施。

第二项机制是模块化的方言命名空间（`Dialect`）。MLIR 将特定抽象层或硬件领域的自定义操作集、数据类型与属性封装在带独立前缀的方言命名空间下。典型 AI 编译管线在顶层用高层可移植算子方言 `stablehlo` 或 `tosa` 承接前端图，操作无别名副作用的不可变抽象张量值（如 `tensor<128x64xf16>`）；在中上层转入结构化线性代数方言 `linalg` 暴露并行轴与归约轴映射，并完成缓冲化（bufferization，把不可变抽象张量值转换为指向具体物理内存缓冲区的读写引用的下降步骤，类型变为 `memref<128x64xf16>`）；在中下层转入仿射循环方言 `affine` 或结构化控制流方言 `scf` 配合 `gpu`、`nvgpu` 表达分块循环与矩阵指令；最底层则降入 `llvm`、`nvvm` 或 `rocdl` 指令集方言产出机器码。

第三项机制是同模块多方言合法并存与渐进式部分下降（progressive and partial lowering）。不同于两套独立 IR 之间全有或全无的整图翻译，MLIR 允许不同抽象层级的多种方言操作同时合法并存于同一内存模块内。编译器每次只运行一个职责单一的小步转换遍，将满足匹配条件的部分高层操作就地替换为下一层方言操作，其余节点保持不动直至逐步消解完毕，其分流过程如图所示。

![多方言中间表示允许外部库调用方言与结构化循环方言在同一模块内合法并存，按小步增量方式将融合循环逐步下降为目标机器指令。](fig/mlir_progressive_lowering.svg){width=88%}

下面的 `progressive_dialect_lower` 函数用纯 Python 标准库模拟了从 `tosa` 高层图方言分三步渐进部分下降并按需分流的过程，如下所示。

```python
def progressive_dialect_lower(high_level_ops):
    """模拟多方言中间表示从高层张量图逐步部分下降为混合外部调用与底层指令的过程。"""
    stages = [list(high_level_ops)]
    # 第一步将高层图方言下降为结构化线性代数方言，并把相邻逐元素算子合并进同一结构化区域
    s1 = []
    i = 0
    while i < len(high_level_ops):
        if i + 1 < len(high_level_ops) and high_level_ops[i : i + 2] == ["tosa.add", "tosa.relu"]:
            s1.append("linalg.generic_bias_relu")
            i += 2
        elif high_level_ops[i] == "tosa.matmul":
            s1.append("linalg.matmul")
            i += 1
        else:
            s1.append(high_level_ops[i])
            i += 1
    stages.append(s1)

    # 第二步在同一模块内执行按需分流，矩阵乘绑定外部库方言，融合算子下降为结构化循环方言
    s2 = []
    for op in s1:
        if op == "linalg.matmul":
            s2.append("func.call_extern_gemm")
        elif op == "linalg.generic_bias_relu":
            s2.append("scf.for_bias_relu")
        else:
            s2.append(op)
    stages.append(s2)

    # 第三步仅把剩余循环方言继续下降至底层指令集方言，外部调用接口保持原样并存
    s3 = ["llvm.loop_bias_relu" if op == "scf.for_bias_relu" else op for op in s2]
    stages.append(s3)
    return stages
```

在第二步生成的中间快照 `["func.call_extern_gemm", "scf.for_bias_relu"]` 中，函数调用方言 `func` 与结构化循环方言 `scf` 直接并存于同一模块序列；第三步转换遍仅把 `scf` 循环下降为 `llvm.loop_bias_relu`，而外部库调用节点原样保留至链接阶段。

第四项机制是声明式算子规范与模式改写代码生成。编译器开发者只需在声明式描述文件中定义算子的类型约束、属性字段及“源子图模式替换为目标子图模式”的代数规则，构建工具便能自动生成 C++ 算子类、静态不变量校验器以及贪心模式匹配改写驱动引擎，大幅降低了接入自研芯片方言的机械编码负担。

## 机器学习编译目标、跨层模块与双横轴分析框架

从系统工程视角概括，陈天奇等人在机器学习编译（Machine Learning Compilation，简称 MLC，把开发形态的模型计算图自动化变换与优化为高效部署产物的编译体系）框架中提出了三项核心目标[^731-mlc-course]。第一是集成与最小化部署运行依赖，剥离庞大的 Python 解释器与训练框架库，将必需的算子核函数、静态内存分配器与轻量驱动封装打包为自包含产物，嵌入高并发 C++/Rust 服务进程或端侧微控制器。第二是释放异构硬件原生算力，使高层张量运算对齐目标芯片的专用矩阵单元、片上 SRAM 与异步 DMA 流水，并在自生成融合核与厂商手写算子库间择优分派。第三是自动化通用变换与性能优化，把代数简化、算子融合、显存复用与自动调优沉淀为可复用编译遍。

[^731-mlc-course]: 陈天奇等人在开源课程《Machine Learning Compilation》（mlc.ai）及 Apache TVM 跨层架构（Relax 与 TensorIR）中系统提出了机器学习编译三大目标、张量函数抽象、目标传递风格外部库调用以及单模块跨层协同演化的设计方法。

兑现这三项目标依赖两项程序组织抽象。其一是张量函数的数学语义与具体实现相分离，同一输入输出张量语义在编译中途既可表示为图节点，也可表示为显式循环张量程序或外部厂商库调用。其二是在单一跨层容器 `IRModule` 内混编并协同演化多层函数。早期编译器把图级与循环级隔离在两套单向导出的独立容器中，导致高层融合看不见下层循环访存特征，也难以在分派外部矩阵乘库的同时融合相邻尾随算子。现代跨层 `IRModule` 允许计算图入口函数 `@main`、显式循环级张量程序函数与外部库符号共存于同一编译模块内相互调用；跨层调用统一采用目标传递风格（destination-passing style，简称 DPS，由调用方预先分配好输出缓冲区并作为显式参数传入被调函数以消除内部隐式堆分配的调用约定），使顶层图静态内存规划器能够统一统筹全部跨层调用的显存复用，其协同架构如图所示。

![跨层编译模块借助目标传递风格在同一容器内协同编排预编译厂商算子库与自生成张量循环函数，省去中间张量写回片外显存的带宽开销。](fig/cross_layer_irmodule.svg){width=90%}

下面的代码展示了在单一跨层容器 `CrossLayerIRModule` 内将线性层接偏置与激活子图混合演化的核心结构，如下所示。

```python
def fused_bias_relu_tir(mm_buf, bias_vec, out_buf, m_dim, n_dim):
    """张量程序显式双重循环，单次遍历完成偏置相加与激活写出。"""
    for i in range(m_dim):
        for j in range(n_dim):
            val = mm_buf[i * n_dim + j] + bias_vec[j]
            out_buf[i * n_dim + j] = val if val > 0.0 else 0.0


class CrossLayerIRModule:
    """同模块容纳计算图节点、张量循环函数与外部库符号的跨层容器。"""

    def __init__(self, graph_steps):
        self.graph_steps = list(graph_steps)
        self.tir_functions = {}
        self.extern_libs = {}

    def lower_matmul_and_fuse_epilogue(self):
        """矩阵乘改写为外部库分派，偏置与激活合并为张量循环函数。"""
        self.extern_libs["vendor_gemm"] = vendor_matmul_lib
        self.tir_functions["fused_bias_relu"] = fused_bias_relu_tir
        self.graph_steps = [
            ("call_extern", "vendor_gemm"),
            ("call_tir", "fused_bias_relu"),
        ]
```

演化前三个图算子逐个独立运行，共需向片外全局存储写出 3 次完整矩阵缓冲区；调用 `lower_matmul_and_fuse_epilogue` 后，计算密集的矩阵乘分派至外部高性能库 `vendor_gemm`，访存受限的偏置加法与激活合并为同模块张量循环函数 `fused_bias_relu_tir` 并直接写入预分配的 `out_buf`，在保持浮点数值结果零误差一致的同时，将片外全局缓冲区写回次数从 3 次降至 2 次。

后续 7.3.2 至 7.3.5 沿多层表示逐层展开各类优化技术时，均可置于两条正交分析坐标轴（辅以形状元数据静态或动态已知的时态条件）中审视其工程权衡，四象限格局如图所示。

![贯穿后续各小节的编译优化技术可按变换保持严格数学等价或允许近似松弛、优化决策由确定性手工规则或代价模型自动搜索驱动定位在四个象限中。](fig/optimization_axes.svg){width=90%}

第一条坐标轴（纵轴）衡量变换的等价性强度。下端“严格等价区”涵盖常量折叠、死代码消除、不改变归约累加次序的逐元素纵向融合（7.3.3）及纯循环分块重排（7.3.4），对任意合法输入严格逐位保真，可作为默认开启的安全基础遍。由于 IEEE 754 有限精度浮点运算不满足严格加法结合律，$(a + b) + c$ 在尾数舍入下未必逐位等于 $a + (b + c)$（2.1.2），诸多高收益突破位于上端“近似与松弛等价区”，例如并行树形归约与分块在线 Softmax（7.4.4、7.4.6）重排了尾数舍入次序，张量核心 FP16 或 BF16 混合精度累加与 INT8、INT4 量化融合解码（7.3.3，压缩原理见 6.3.1）引入有界低精度近似，7.3.2 的松弛图超优化更允许局部不等价变换并自动合成轻量校正算子以恢复统计精度。

第二条坐标轴（横轴）区分优化决策的生成机制。左端“确定性手工规则区”依托预设代数恒等式或支配树贪心融合判据（7.3.3）运行，编译仅需数毫秒且行为完全可预测，但人工规则难以穷举新算子组合与跨代芯片的缓存带宽差异。右端“代价模型自动搜索区”形式化定义候选变换空间，在图级通过自动枚举配合定理证明器发现新等价子图替换规则（如 TASO，7.3.2），在循环级结合真机测速与机器学习代价模型在百万级分块流水配置中自动寻优（如 AutoTVM 与 Ansor，7.3.4），工程上常把离线搜索所得的最优配置持久化缓存以摊薄分钟至小时级的寻优耗时。

## 开放模型交换格式、零拷贝序列化与动态时代演进

除在训练框架内直接编译外，工业界为解耦多训练框架与多部署芯片还推进过离线开放模型交换路线，即将训练好的计算图拓扑与权重导出为中立标准文件，交由各芯片独立推理引擎加载编译。其代表标准是 2017 年起普及的开放神经网络交换格式（Open Neural Network Exchange，简称 ONNX，用中立标准算子集描述跨框架计算图与权重的开放文件规范），核心是一套按版本号迭代的标准算子集（`Opset`），使导出的 `.onnx` 模型能够跨平台接入 ONNX Runtime、TensorRT 或端侧 NPU 推理引擎。

当大模型文件落盘并在部署节点启动加载时，底层二进制序列化机制直接决定了冷启动延迟与 CPU 主机峰值内存，主要分为两类方案。第一类是以 Protocol Buffers（简称 Protobuf，标准 `.onnx` 默认编码，原理见 4.3.1）为代表的树式变长流反序列化格式，按标签长度值编码（tag-length-value，简称 TLV，以标识符、字节长度与负载三元组依次串联变长数据的编码方式）递归打包。因前序变长字段解析前无法随机定位后续张量且未按硬件页对齐，加载器必须从头顺序扫描字节流、在主机堆内存中逐一分配对象并拷贝权重负载，带来明显启动延迟与近两倍模型体积的主机内存瞬时峰值。

第二类是以 FlatBuffers（用于移动端 `.tflite`）及现代纯权重容器 `safetensors` 为代表的平坦偏移表零拷贝格式[^731-flat-formats]。文件前端集中存放定长或可随机索引的张量字节偏移目录表，紧随其后按内存页或缓存行对齐平铺存放未经转码的原始张量字节块；加载器只需调用操作系统虚拟内存文件映射接口 `mmap`（4.1.9）将文件映射进进程地址空间，按目录偏移即可在 $O(1)$ 时间内以内存视图指针直接切片读取任意权重，省去堆解包与内存拷贝。下面的 `pack_flat_tensor_archive` 与 `zero_copy_slice_tensor` 函数演示了这一零拷贝直读机制，如下所示。

[^731-flat-formats]: Google FlatBuffers 借助相对偏移虚表支持对齐张量免解包随机访问；Hugging Face 推广的 `safetensors` 剥离了任意代码执行风险（根除了早期依赖 Python `pickle` 反序列化权重带来的恶意代码注入漏洞，安全背景见 9.1.2），仅以极简元数据偏移目录衔接对齐的原始权重区，已成为开源大模型权重分发与 `mmap` 零拷贝加载的事实标准。

```python
def pack_flat_tensor_archive(named_tensors):
    """构造带定长偏移目录表的平坦权重归档以支持零拷贝直读。"""
    entries = list(named_tensors.items())
    # 头部含 4 字节张量数与每项 24 字节的定长偏移目录
    header_size = 4 + 24 * len(entries)
    dir_chunks = [struct.pack("<I", len(entries))]
    payload_chunks = []
    cur_offset = header_size
    for name, values in entries:
        raw_name = name.encode("utf-8")[:16].ljust(16, b"\x00")
        raw_data = struct.pack(f"<{len(values)}f", *values)
        dir_chunks.append(struct.pack("<16sII", raw_name, cur_offset, len(values)))
        payload_chunks.append(raw_data)
        cur_offset += len(raw_data)
    return b"".join(dir_chunks) + b"".join(payload_chunks)


def zero_copy_slice_tensor(buffer_obj, target_name):
    """扫描定长偏移目录表，以零拷贝内存视图直接切片目标张量。"""
    view = memoryview(buffer_obj)
    (num_tensors,) = struct.unpack_from("<I", view, 0)
    for idx in range(num_tensors):
        raw_name, byte_offset, count = struct.unpack_from("<16sII", view, 4 + idx * 24)
        name = raw_name.rstrip(b"\x00").decode("utf-8")
        if name == target_name:
            return view[byte_offset : byte_offset + count * 4], count
    raise KeyError(target_name)
```

在拓扑固定的视觉语音模型及无 Python 环境的嵌入式端侧部署中，离线静态整图交换至今行之有效；但进入大语言模型时代后，云端主流栈普遍从离线整图导出转向了平坦零拷贝权重配合宿主内原位动静融合即时编译的路线，两者的系统对比如图所示。

![现代大模型系统转向用平坦偏移表配合虚拟内存映射实现权重零拷贝加载，并在动态宿主框架内原位捕获热点子图完成多层即时编译。](fig/flat_mmap_vs_jit.svg){width=92%}

促使离线静态整图交换路线在大模型场景退居辅助地位的系统根因有三点。第一，标准算子集更新滞后于高频定制融合核函数，片上分块注意力（7.4.6 的 FlashAttention 各代变体）、子字节分组反量化与混合专家模型（Mixture-of-Experts，简称 MoE，每层由门控网络按输入特征动态激活少量专家子网络的稀疏结构，见 7.4.7）路由算子快速迭代；导出时若拆解为基础加乘切片原语，下游引擎极难逆向还原出免 HBM 写回的融合核函数，若塞入私有自定义插件又丧失跨芯片可移植性。第二，自回归推理控制流与运行时物理显存表紧密耦合，服务同时交织变长预填充与逐词元解码（8.2.2），连续批处理队列与分页键值缓存（Paged KV Cache，按固定物理块非连续存放历史键值向量的显存管理机制，见 8.2.2）块表每步动态改写，加上 MoE 门控下标等数值依赖动态性无法仅靠静态形状分桶覆盖，难以脱离宿主调度器固化为孤立静态单图。第三，百亿至万亿参数模型广泛穿插跨卡张量并行与全归约集合通信（8.1.5、8.2.4），难以压缩进单设备视角的静态交换文件。

现代大模型编译栈因此重构了软硬件分工，由 `safetensors` 等平坦偏移表格式专职负责纯权重参数的 `mmap` 零拷贝高速映射，把模型拓扑、分布式通信编排与连续批处理调度保留在 Python 宿主框架内，在启动或运行期通过 `torch.compile` 原位捕获局部无分支热点子图，经多层中间表示编译生成融合核函数并与顶尖手写算子库协同运行。沿着这一多层下降阶梯，下一小节 7.3.2 将正式进入最高层的图级中间表示，剖析动态字节码图捕获、符号形状推导以及严格与松弛图改写机制。

## 参考来源

| 来源类型 | 文献、课程或规范名称 | 核心对应内容 |
| --- | --- | --- |
| 开源课程 | 陈天奇等，Machine Learning Compilation（机器学习编译开源课程，mlc.ai，2022 年） | 机器学习编译三大系统目标、张量函数抽象、目标传递风格与跨层 `IRModule` 同模块协同演化 |
| 学术论文 | Tianqi Chen, Thierry Moreau, Ziheng Jiang 等，TVM: An Automated End-to-End Optimizing Compiler for Deep Learning（OSDI，2018 年） | 面向异构加速器的多层深度学习编译架构、计算与调度分离及端到端优化管线 |
| 学术论文 | Chris Lattner, Mehdi Amini, Uday Bondhugula 等，MLIR: Scaling Compiler Infrastructure for Domain Specific Computation（CGO，2021 年） | 统一 `Operation` 递归结构、方言命名空间并存、渐进式部分下降与声明式改写基础设施 |
| 高校课程 | 加州大学圣迭戈分校（UCSD）CSE 234《Data Systems for Machine Learning》与卡内基梅隆大学（CMU）10-414/714《Deep Learning Systems》讲义 | 前端算子与后端异构硬件组合爆炸定量账本、编译变换等价性强度与自动搜索双横轴框架 |
| 学术论文 | Jason Ansel 等，PyTorch 2: Faster Machine Learning Through Dynamic Python Bytecode Transformation and Graph Compilation（ASPLOS，2024 年） | 大模型时代原位动静融合即时图捕获编译对离线静态整图导出路线的演进替代机理 |
| 工业规范 | ONNX 开放神经网络交换规范（onnx.ai）、Google Protocol Buffers / FlatBuffers 架构文档与 Hugging Face `safetensors` 格式规范 | 跨框架计算图标准算子集、树式变长 TLV 字节流反序列化与平坦偏移表 `mmap` 零拷贝加载 |
