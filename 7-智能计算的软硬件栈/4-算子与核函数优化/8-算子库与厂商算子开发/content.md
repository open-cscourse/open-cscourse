# 算子库与厂商算子开发

在 7.4.2 的分块矩阵乘法分析中，一个针对 $128 \times 128 \times 32$ 分块调优的核函数（kernel，发射到加速器计算核心上并行执行的底层设备程序）可以在规整大方阵上逼近矩阵计算单元的算力上限。然而，当这个独立核函数走向生产级深度学习框架交付时，立刻会遭遇一系列严苛的系统工程挑战。同一个线性层算子（operator，框架计算图中的高层数学运算接口）在大语言模型预填充阶段处理的是外维达数千的计算密集型大矩阵，进入自回归逐词元解码阶段后面对的却变成了行数仅为 1 至 16 的瘦长矩阵；输入张量的尾维步长未必满足 128 位宽向量加载对齐，单次调用允许借用的临时显存预算随并发负载剧烈波动，数以万计的分块与融合模板实例会引发动态库体积膨胀与冷启动编译延迟，不同硬件厂商的后端插件与低精度浮点累加次序还会带来跨芯片数值对齐难题。与此同时，前几小节的核函数主要建立在 5.3.1 至 5.3.3 图形处理器（graphics processing unit，简称 GPU）的隐式硬件缓存与单指令多线程（single instruction, multiple threads，简称 SIMT，由成百上千条硬件线程共享指令流并借线程束零开销切换掩盖访存延迟）模型之上；而在 7.1.4 剖析的华为昇腾达芬奇（DaVinci）架构与 7.1.5 介绍的谷歌张量处理器等专用神经网络处理器（neural processing unit，简称 NPU，面向张量代数定制数据通路的领域专用加速器）上，多级片上便笺式存储与异步搬运计算队列完全向软件显式暴露，要求开发者转向以片上队列和软件双缓冲流水为核心的厂商核函数开发范式。

## 算子库分层架构、工作区协议与编译缓存

倘若将动态形状分支、内存对齐回退路径以及不同芯片代际的分块参数全部塞进同一个庞大的核函数源文件，核心内层循环会因分支发散与寄存器溢出而严重退化，新增一代硬件更会令代码库难以维护。为了在保持底层微内核紧凑指令流的同时向上层框架提供稳定接口，工业级高性能算子库普遍采用对外契约接口层、启发式剪枝与测速缓存层、参数化微内核模板层相互分离的三层解耦架构，并通过动态后端插件接入上层框架，整体结构如下图所示。

![工业级算子库的三层解耦架构与多后端动态插件挂载机制，实现前端数学契约、中层启发式调度与底层参数化微内核的职责分离。](fig/oplib_layers.svg){width=92%}

位于顶层的对外契约接口与描述符层负责向框架暴露与微内核实现无关的数学运算契约。无论是 NVIDIA 平台的闭源线性代数库 cuBLAS、深度神经网络库 cuDNN，还是华为昇腾神经网络计算架构（compute architecture for neural networks，简称 CANN，昇腾全栈异构计算软件平台）中的昇腾算子库（Ascend Operator Library，简称 AOL，对外提供 `aclnn` 系列两段式 C 语言接口），都通过不透明的张量描述符（tensor descriptor，显式记录张量各维形状、各维步长、数据类型与起始地址对齐字节数的元数据对象）以及算子描述符收拢物理排布与尾声融合属性。借助描述符中的步长抽象（排布代数见 7.4.1），上层框架在遇到转置视图或子张量切片时无需提前发起显存重排拷贝，只需更新描述符元数据即可交由底层算子库直接寻址。

位于中层的多引擎启发式剪枝与测速缓存层承担运行时分派职责。同一数学算子在底层通常备有适用区间各异的多套算法引擎，例如卷积算子下并存着直接分块卷积、7.4.3 的 Im2Col 转矩阵乘以及小卷积核快速算法 Winograd，矩阵乘算子下并存着标准二维分块引擎与沿归约维切分并行累加的 Split-K 引擎（见 7.4.2）。调度层收到描述符后先做合法性硬剪枝，利用指针地址模运算与硬件片上缓冲容量上限剔除不满足向量化对齐或超出调用方临时显存预算的候选引擎；接着依据离线拟合的 5.2.3 屋顶线代价模型执行启发式排序（heuristic ranking，利用经验公式快速估算各候选引擎在当前形状下的执行耗时），或在自动调优模式下对排名前列的候选引擎做极短轮次的板上实测计时，再将胜出引擎记录到驻留中央处理器（central processing unit，简称 CPU）主机内存的形状测速缓存表中，使后续相同形状与步长特征的调用以常数时间直接命中最佳实现。

位于底层的参数化微内核模板层专注于针对单一特化配置充分发挥目标芯片的计算吞吐与片上带宽。典型代表是 NVIDIA 开源的 C++ 线性代数模板库 CUTLASS（CUDA Templates for Linear Algebra Subroutines，将矩阵乘拆解为设备网格、线程块共享内存流水、线程束片段与张量核心指令四层可组合模板的代码库），它在编译期将分块尺寸与尾声偏置激活实例化为零运行时分支的紧凑机器码；昇腾生态的开源模板库 Catlass 同样沿用这一分层组件化思想复用矩阵与向量流水模块。另一条跨平台路线是以开源算子库 FlagGems 为代表的块级语言方案，该方案使用 7.4.5 介绍的 Triton 语言编写参数化算子模板，依托各芯片厂商维护的 7.3.5 块级中间表示编译器后端下降至不同硬件指令集，显著降低了多芯片生态重复开发基础算子库的工程成本。

在运行期生命周期管理上，高性能算子库遵循一条铁律，即核函数发射路径严禁在内部私自调用底层驱动的物理显存分配与释放接口（如 CUDA 的 `cudaMalloc` 与 `cudaFree`，或昇腾运行时的 `aclrtMalloc` 与 `aclrtFree`）。其原因有三方面。第一是全局同步停顿，驱动级物理显存分配通常持有设备级互斥锁并强制排空当前设备上的异步执行队列，一次微秒级的核函数计算若夹杂一次驱动分配，会在异步流水线上制造毫秒级的空转气泡。第二是破坏框架显存池的统一预算，如 7.2.1 所述，现代深度学习框架启动后会通过块状缓存显存分配器（caching allocator，预先向驱动申请大块物理显存并在用户态按块切分复用的零同步内存池）接管绝大部分设备内存，算子库若绕过框架私自向驱动申请空间，极易在框架缓存池尚有充裕空闲块时触发显存耗尽（out-of-memory，简称 OOM）错误。第三是违背静态计算图捕获要求，在 8.1.8 与 8.2.2 广泛采用的设备计算图捕获重放机制（如 CUDA Graph 或昇腾 ACL Graph）中，整段执行序列必须在固定不变的虚拟显存地址上反复重放，任何运行期动态变更地址的分配调用都会直接令图捕获失效。

然而，许多高性能算法确实需要一块生命周期仅限于单次算子调用的片外临时缓冲。例如在外维 $M$ 与 $N$ 很小而归约维 $K$ 极大的瘦长矩阵乘中，Split-K 算法将 $K$ 维切成 $S$ 段交由不同计算核心并行算出 $S$ 份单精度部分和，再归约相加得到最终结果，期间必须占用 $S \times M \times N \times 4$ 字节的片外临时存储。工业级算子库通过上下文句柄（context handle，进程初始化时创建一次并绑定异步设备流与主机测速缓存的长期会话对象）配合两阶段外部临时工作区（external workspace，由调用方从自身缓存显存池临时借给算子库使用的无状态缓冲区）协议化解这一矛盾，具体交互时序如下图所示。

![外部临时工作区的两阶段无状态借用时序，由框架块状缓存显存池零同步切出临时空间，避免核函数内部调用驱动分配接口阻塞异步流。](fig/workspace_protocol.svg){width=92%}

昇腾 CANN 的 `aclnnMatmulGetWorkspaceSize` 配合 `aclnnMatmul` 以及 NVIDIA cuBLASLt 均采用这一两阶段协议。在阶段一查询与规划中，框架传入上下文句柄、张量描述符以及当前允许借用的最大临时显存上限 `workspace_limit_bytes`，算子库在内部过滤出不超过该预算的最优引擎并返回其精确所需的临时字节数 `workspace_bytes`，此时不发射任何设备核函数；随后框架直接从自身的块状缓存显存池中以指针偏移方式零同步切出对应容量的临时切片；在阶段二无状态执行中，框架将输入输出张量指针与该工作区指针一并传入算子库异步下发微内核，下发返回后即可在同一设备流顺序下将该工作区标记为可复用。下面的 `select_and_cache_engine` 函数展示了调度层在对齐约束与工作区预算下执行引擎剪枝、选优与形状缓存的核心逻辑。

```python
def select_and_cache_engine(shape_key, engines, workspace_limit_bytes, tuning_cache):
    """在调用方给定的临时工作区预算内过滤合法微内核引擎，实测选优并写入形状缓存。"""
    cache_key = (shape_key, workspace_limit_bytes)
    if cache_key in tuning_cache:
        winner = tuning_cache[cache_key]
        return {"engine": winner["name"], "workspace_bytes": winner["ws"], "cache_hit": True}
    M, N, K, elem_bytes = shape_key
    best = None
    for eng in engines:
        # 校验硬件对齐约束与外部临时工作区显存上限
        if K % eng["align_k"] != 0 or N % eng["align_n"] != 0:
            continue
        ws_bytes = (eng["split_k"] * M * N * 4) if eng["split_k"] > 1 else 0
        if ws_bytes > workspace_limit_bytes:
            continue
        est_ms = eng["cost_fn"](M, N, K, elem_bytes)
        if best is None or est_ms < best["ms"]:
            best = {"name": eng["name"], "ws": ws_bytes, "ms": est_ms}
    if best is None:
        raise RuntimeError("没有满足当前对齐约束与工作区显存上限的可用微内核引擎")
    tuning_cache[cache_key] = best
    return {"engine": best["name"], "workspace_bytes": best["ws"], "cache_hit": False}
```

以问题形状 $M = 64, N = 64, K = 2048$ 的半精度矩阵乘为例，`cache_key` 同时纳入了形状元组与工作区上限 `workspace_limit_bytes`。当系统显存充裕、传入 128 KiB 预算时，调度器选出耗时仅 0.19 ms 但需借用 $4 \times 64 \times 64 \times 4 = 65536$ 字节（即 64 KiB）临时空间的 4 路 Split-K 引擎；当显存趋于紧张、调用方传入 0 字节预算时，调度器自动剪枝淘汰 Split-K 引擎，平稳退回无需额外工作区、耗时 0.42 ms 的标准分块引擎。

除运行期形状测速缓存外，大型算子库还需治理二进制体积膨胀与冷启动编译延迟。微内核模板对数据类型、分块尺寸、芯片代号与尾声融合开关做笛卡尔积展开后可达数万个实例，全量静态预编译会令动态库膨胀至数吉字节。现代算子库因此对高频标准形状采用离线预编译多架构胖二进制（fat binary，简称 fatbin，在单个可执行段中封装多代硬件机器码并按需延迟加载的二进制包），对长尾融合组合则在首次命中时触发即时编译（just-in-time compilation，简称 JIT，在程序运行期根据实参特征动态编译生成目标机器码的技术），并以算子源码摘要、编译器版本、芯片指令集代号及特化常量元组计算的哈希值为键，将编译产物落盘至持久化二进制缓存目录，使服务重启后的冷启动耗时从数十秒缩短至毫秒级。在多芯片共存的框架生态中，框架主干仅保留统一的设备抽象接口与扩展设备钩子（如 PyTorch 的 `PrivateUse1` 分派键），各芯片厂商通过独立动态共享库插件（如昇腾 `torch_npu` 插件）在进程启动时挂载各自的缓存显存分配器、流同步原语与算子绑定，无需侵入修改框架主干源码即可接入完整异构算子栈。

## 自定义算子框架接入与五级工程验证

当模型研发遇到标准算子库尚未覆盖的新型融合结构（例如将旋转位置编码、门控激活与反量化合并在单次片上访存中的定制核函数，或新型稀疏注意力变体）时，就需要编写自定义算子（custom operator，由用户自行实现底层设备核函数并注册到框架计算图中的扩展算子）。将一个 C++、CUDA 或 Ascend C 核函数接入现代深度学习框架并交付生产，必须打通三项框架注册机制并通过由浅入深的五级工程验证阶梯，完整脉络如下图所示。

![自定义算子接入深度学习框架的三项注册机制，以及从高精度黄金参考双容差核验到整网端到端训练收敛的五级工程验证阶梯。](fig/custom_op_verify.svg){width=92%}

框架接入的第一环节是算子模式声明（operator schema declaration，向框架注册中心声明算子名称、参数类型及读写别名契约的签名规范）与元函数（meta function，不分配物理显存也不启动设备核函数、仅根据输入形状和类型推导输出张量形状与步长的纯元数据函数）。模式声明必须如实标注某个输入张量是否发生原地修改（in-place mutation，直接在输入张量原有内存地址上覆写新值的操作），以便配合 7.3.2 图捕获与 7.3.3 内存规划器开展静态显存复用分析；若漏标原地修改或元函数推导步长失准，图编译器会提前回收仍在使用的显存块而引发静默数据破坏。第二环节是设备键多后端分派（dispatch key routing，框架根据输入张量携带的硬件设备标签与混合精度状态在运行时分派表中查表跳转到对应后端包装函数的路由机制），宿主包装函数在此校验张量连续性、提取裸设备指针与当前异步流，按两阶段协议借出临时工作区并下发核函数，使前端模型仅需调用 `.to("npu")` 即可透明切换硬件后端。第三环节面向训练场景，即自动微分反向绑定（autograd backward binding，为前向算子关联反向梯度核函数并指定前向需保存中间张量的求导连接机制，原理见 7.2.2）。为节省训练显存，融合算子通常避免保存庞大的高维前向激活矩阵，转而只保存每行最大值与指数和对数 `logsumexp` 等极小统计摘要，在反向核函数片上高速缓冲内即时重算局部中间值。

代码跑通单个规整样例远不足以保证大规模训练安全。并行核函数中的尾块越界读取、未清零累加器、低精度加法结合序改变或异步队列漏同步，往往在特定长尾形状或数千步迭代累积后才集中爆发。工业交付因此建立了逐级收紧的五级工程验证阶梯。

第一级验证是单算子高精度黄金参考（golden reference，使用更高浮点精度与直观数学定义算出的权威基准结果）与混合精度双容差核验。半精度浮点数（half-precision floating-point，简称 FP16）、脑浮点数（brain floating-point，简称 BF16）的尾数位宽远窄于单精度浮点数（single-precision floating-point，简称 FP32）与双精度浮点数（double-precision floating-point，简称 FP64），加之分块并行归约改变了浮点加法次序，候选核函数输出 $u$ 与上转至 FP64 或 FP32 算出的黄金参考值 $v$ 之间天然存在合法舍入偏差[^748-float-ulp]。若仅用绝对容差 $|u - v| \le \text{atol}$，当输出幅值达 $10^3$ 时 FP16 相邻可表示数的间隔本身已达 $0.5$，合法结果会被误判失败；若仅用相对容差 $|u - v| / |v| \le \text{rtol}$，当参考值接近 $0$（如 $10^{-7}$）时极微小的正常舍入噪底也会令相对误差放大百倍。工程验收因此统一采用绝对与相对联合判定的双容差准则

$$|u - v| \le \text{atol} + \text{rtol} \cdot |v|$$

其中 $\text{atol}$ 负责托住零值附近的舍入噪底，$\text{rtol}$ 负责按幅值比例放宽大数值区间的尾数舍入波动（常见档位如 FP32 取 $\text{atol} = 10^{-5}, \text{rtol} = 10^{-5}$，FP16 取 $\text{atol} = 10^{-3}, \text{rtol} = 10^{-3}$，BF16 取 $\text{atol} = 10^{-2}, \text{rtol} = 1.6 \times 10^{-2}$），并同步强制拦截非数值 `NaN` 与无穷大 `Inf`。下面的 `verify_mixed_precision` 函数展示了该准则的具体核验逻辑。

[^748-float-ulp]: 根据 IEEE 754 标准与机器学习硬件规范（见 2.1.2 浮点数表示），FP32 含 1 位符号、8 位指数与 23 位尾数，在数值 $1.0$ 附近的最小相对间隔 $2^{-23}$ 约为 $1.19 \times 10^{-7}$；FP16 含 5 位指数与 10 位尾数，最小相对间隔 $2^{-10}$ 约为 $9.77 \times 10^{-4}$，最大正有限值为 $65504$；BF16 保留 8 位指数以维持动态范围，尾数缩至 7 位，最小相对间隔 $2^{-7}$ 约为 $7.81 \times 10^{-3}$。经长度 $K$ 的乘加归约后舍入误差上界随步数增长，这也是低精度矩阵乘与归约核函数普遍在片上采用 FP32 累加器的数值根源。

```python
DTYPE_TOLERANCES = {
    "fp32": (1e-5, 1e-5),
    "fp16": (1e-3, 1e-3),
    "bf16": (1e-2, 1.6e-2),
}


def verify_mixed_precision(cand_out, ref_fp64, dtype="fp16", max_outlier_ratio=0.0):
    """按目标数据类型的绝对容差与相对容差联合准则核验候选算子输出与高精度参考值。"""
    if len(cand_out) != len(ref_fp64):
        return {"passed": False, "reason": "length_mismatch", "max_abs_err": math.inf}
    atol, rtol = DTYPE_TOLERANCES[dtype]
    outliers = 0
    max_abs_err = 0.0
    for u, v in zip(cand_out, ref_fp64):
        if math.isnan(u) or math.isinf(u):
            return {"passed": False, "reason": "non_finite", "max_abs_err": math.inf}
        diff = abs(u - v)
        if diff > max_abs_err:
            max_abs_err = diff
        if diff > atol + rtol * abs(v):
            outliers += 1
    ratio = outliers / max(1, len(ref_fp64))
    passed = ratio <= max_outlier_ratio
    return {
        "passed": passed,
        "reason": "ok" if passed else "tolerance_exceeded",
        "max_abs_err": max_abs_err,
        "outlier_ratio": ratio,
    }
```

第二级验证是边角形状与非连续跨步视图压力测试，专门构造五类易触发边界缺陷的输入，包括不能被核数与分块大小整除的奇素数尾块尺寸（如长度 1005 或 4099，检验尾块掩码与循环边界）、某维长度为 0 的空张量（检验宿主包装函数能否安全短路返回而不触发除零或非法网格启动）、转置或切片产生的非连续跨步视图、起始地址偏离自然对齐边界的子张量偏移，以及逼近 FP16 上溢阈值 $65504$ 与下溢非规格化区间的极值数据。

第三级验证是自动微分反向梯度一致性校验。先在 FP64 精度与小尺寸随机张量（如 $8 \times 7$）上执行中心有限差分检验（finite-difference gradient check，对每个输入分量施加微小扰动 $\pm \epsilon$ 并比对数值差商 $(f(x + \epsilon) - f(x - \epsilon)) / (2\epsilon)$ 与解析梯度的数学校验方法，如 PyTorch 的 `gradcheck`），从源头排除链式求导公式或缩放系数推导错误；再切换至目标低精度与真实模型尺寸核对反向输出的双容差，并验证多次反向传播汇聚到同一参数梯度张量时遵循原地累加语义，防止误将已有梯度覆写清零。

第四级验证是运行时系统稳定性与图捕获回归，连续执行上千次算子调用并监测设备已用显存水位保持水平零泄漏，检验多个非默认异步设备流并发下发时无静态全局变量竞争，同时验证算子能够完整通过静态计算图捕获与多轮重放。第五级验证则是整网端到端训练收敛对齐，即使单算子误差满足双容差，有偏舍入引发的单向微小均值漂移在深层网络与数千步优化器更新后仍可能恶化收敛，因此入库前必须固定随机种子、初始化权重与样本批次顺序，将算子替换进真实目标模型连续训练数百至上千步，确认损失下降曲线与各层梯度范数轨迹同基准实现紧密吻合。

## 昇腾异构计算分工与显式片上存储抽象

建立通用算子库的调度与验证体系之后，我们进入专用 AI 加速器底层厂商核函数的实现一层，以华为昇腾平台及其原生算子语言 Ascend C 作为非 GPU 加速器的完整开发范例。对照 5.3.1 至 5.3.3 的 GPU 编程模型与 7.1.4 的达芬奇硬件微架构，昇腾处理器在核函数执行模型与片上存储控制权上呈现出鲜明的结构特征，片上异构核心分工与单核并行指令队列如下图所示。

![昇腾芯片上 AI Core 张量核心与 AI CPU 标量核心的异构分工，以及单核内标量单元向三条独立硬件指令队列异步派发任务的微架构。](fig/davinci_aicore.svg){width=92%}

在一颗昇腾片上系统（system on chip，简称 SoC，将多类计算核心、片上缓存、任务调度器与高带宽内存控制器集成于同一硅片的处理器芯片）内部，主力张量算力由数十个达芬奇架构 AI Core 组成的阵列提供（如 7.1.4 所述，昇腾 910A 采用矩阵与向量同核的 32 核形态，昇腾 910B 起演进为矩阵核与向量核按比例解耦配比），与此同时芯片上还集成了若干运行在设备侧的通用 Arm 标量核心，称为 AI CPU。在算子库工程分工中，所有计算规则、具备高数据并行度的稠密矩阵乘、卷积、归一化、激活与分块注意力算子均使用 Ascend C 编写为 AI Core 核函数，承载深度学习负载九成五以上的运算量；而极少数包含复杂动态数据相关分支、输出长度随输入内容动态变化的集合去重与稀疏元数据重排算子，若退回主机 CPU 执行就必须承受昂贵的外设组件互连高速总线（Peripheral Component Interconnect Express，简称 PCIe，连接主机处理器与外部加速卡的高速串行通信总线）往返拷贝开销，此时便交由可直接读写设备高带宽内存（high bandwidth memory，简称 HBM，采用三维堆叠封装实现超高访存带宽的片外显存）的片上 AI CPU 就近完成，实现数据在加速卡侧的全程闭环。

聚焦单个 AI Core 内部，它没有 GPU 流式多处理器中成百上千条标量线程与硬件线程束切换的概念，取而代之的是由单个标量计算单元（Scalar unit，负责顺序取指、循环地址递推与向其余引擎派发异步指令的控制核心）统一指挥多条各带独立先进先出（first-in, first-out，简称 FIFO）指令队列的专用执行引擎协同运转。这些并行引擎包括单拍即可在三维空间内完成 $16 \times 16 \times 16$ 共 4096 次 FP16 乘加的立方体矩阵计算单元（Cube unit）、执行高宽度单指令多数据（single instruction, multiple data，简称 SIMD，单条指令同时对向量寄存器内数十个数据元素执行相同运算的并行方式）算术与激活归约的向量计算单元（Vector unit），以及基于异步直接内存访问（direct memory access，简称 DMA，无需标量核逐字搬运即可在多级存储间成块传输数据的硬件机制）并在传输途中随路完成分形格式转换与转置的存储转换单元（memory transfer unit，简称 MTE，细分为片上缓冲间搬运的 MTE1、全局到片上搬入的 MTE2 与片上到全局写回的 MTE3）。

围绕这一硬件结构，Ascend C 在标准 C++ 语法之上提供了分级抽象接口。核函数使用执行空间限定符标识运行域，其中 `__global__ __aicore__` 修饰由任务调度器在多个 AI Core 上并发启动的核函数总入口，`__aicore__ inline` 修饰单个 AI Core 内部调用的算子类成员方法。编程接口自底向上分为多层，最底层的 0 级指令级接口（如发起分块搬运的 `DataCopy` 以及驱动向量单元逐元素运算的 `Add`、`Muls`、`Exp`）直接映射单条硬件队列指令，赋予调优专家精确控制片上偏移的能力；中间层封装常见复合向量计算模式；最高层则提供 `Matmul`、`Softmax` 等高阶算法模板对象，自动接管矩阵通路内部繁琐的子分块重排与同步事件，使开发者在编写融合算子时得以用高阶 `Matmul` 算出矩阵分块后直接在片上衔接 0 级向量指令完成自定义后处理。

与 GPU 依靠硬件自动管理一级和二级数据缓存不同，达芬奇 AI Core 内部配置了完全由软件显式编排空间的四级片上便笺式存储。若让程序员直接用裸指针硬编码各块物理缓冲偏移，并手工配对底层硬件事件锁（`SetFlag` 与 `WaitFlag`）来同步 MTE2、Cube、Vector 与 MTE3 队列，极易因漏写同步导致数据脏读或因配对顺序颠倒引发硬件死锁。Ascend C 因此引入了张量作用域载体、逻辑存储位置与管道队列资源管理器三组结构化抽象，它们同物理存储部件的映射关系如下图所示。

![达芬奇核心四级显式片上存储与 Ascend C 张量作用域、逻辑存储位置及管道队列资源的硬件映射关系。](fig/ascendc_mem.svg){width=92%}

第一组抽象是严格隔离片外与片上地址空间的全局张量 `GlobalTensor<T>` 与局部张量 `LocalTensor<T>`。`GlobalTensor<T>` 封装驻留在核外全局存储（Global Memory，简称 GM，物理上对应片外 HBM 与核间共享二级缓冲）中的输入、输出与外部临时工作区数据，核函数入口收到裸设备指针后先调用 `SetGlobalBuffer` 绑定当前核心负责的区间；计算单元 Cube 与 Vector 没有任何直连全局存储的通路，一切读写都必须经 MTE 搬运指令中转。`LocalTensor<T>` 则封装核内高速片上缓冲中的数据块句柄，是所有算术计算指令唯一合法的操作数载体。受片上总线物理位宽约束，MTE 在全局存储与片上缓冲间的搬运以及向量指令寻址均须遵循 32 字节最小物理搬运块（`DataBlock`）对齐，对应 16 个 2 字节的 FP16 或 BF16 元素，或者 8 个 4 字节的 FP32 元素。

第二组抽象是解耦算法流水角色与物理硬件地址的逻辑存储位置 `TPosition`。如上图所示，在下半部分的向量与统一写回通路上，经 MTE2 搬入核内的数据落入逻辑位置 `VECIN`，向量多步复合运算所需的片上草稿缓冲使用逻辑位置 `VECCALC`，算毕待 MTE3 写回全局存储的结果放入逻辑位置 `VECOUT`，这三个逻辑位置在物理上均驻留于核内统一缓冲（Unified Buffer，简称 UB，供向量单元读写并作为所有计算结果导出核心必经出口的片上高速存储）之内。在上半部分的矩阵通路上，经 MTE2 搬入核内一级缓冲 L1 的左右矩阵大块对应逻辑位置 `A1` 与 `B1`，经 MTE1 随路重排送入紧贴矩阵单元的 L0A 与 L0B 缓冲后对应 `A2` 与 `B2`，经 Cube 算出的 FP32 累加部分和驻留在物理累加器 L0C 即逻辑位置 `CO1` 中，累加完毕随路执行量化或激活时再下移汇入 UB 输出区导出芯片。借助 `TPosition` 间接层，编译器可静态检验搬运源目位置在物理连线上是否可达，并在跨代芯片缓冲调整时保持源码兼容。

第三组抽象是统一托管片上槽位与跨队列同步的全局管道 `TPipe` 与缓冲队列 `TQue<TPosition, BUFFER_NUM>`。由于单核 UB 容量仅百余至数百千字节（如昇腾 910A 为 256 KiB，910B 单向量核为 96 KiB），核内严禁运行动态堆内存分配器。核函数初始化时创建唯一的 `TPipe` 实例，针对各输入输出角色声明绑定逻辑位置与槽深度的 `TQue` 队列（如 `TQue<QuePosition::VECIN, 2> inQueueX`），并调用 `pipe.InitBuffer(inQueueX, BUFFER_NUM, tileBytes)` 在 UB 上按 32 字节对齐静态切分出 `BUFFER_NUM` 块（单缓冲取 1，双缓冲取 2）固定物理槽位。`TQue` 的精妙之处在于将片上缓冲槽的申请释放与并行硬件指令队列间的生产者消费者事件同步合二为一，程序员调用队列出入队接口时，编译器自动在生成的指令流中补齐底层硬件事件发送与等待指令。

## 多核对齐切分与三级双缓冲流水线

依托上述存储与队列抽象，一个完整的 Ascend C 算子沿“主机端预计算切分参数—多核并发认领数据段—核内三级双缓冲流水循环”两级空间切分与一级时间流水推进，32 字节对齐的多核切分示例与核内四步队列原语闭环如下图所示。

![主机端按 32 字节物理块对齐的 SPMD 多核切分示例，以及核内缓冲队列通过四步生命周期原语驱动跨队列隐式同步的闭环。](fig/spmd_tiling_tque.svg){width=92%}

在空间切分上，并发启动的多个 AI Core 执行同一份核函数机器码，遵循单程序多数据（single program, multiple data，简称 SPMD，多个处理器核心运行相同程序逻辑、各自根据核心编号处理全局数据不同分片的并行模式）范式。每个核心启动后调用 `GetBlockIdx()` 获取自身逻辑核编号（范围从 $0$ 到 `GetBlockNum() - 1`）以定位所属全局存储区间，并在核内将单核数据进一步切分为适配 UB 单槽容量 `tile_cap` 的微块循环流转。工程上将计算两级切分参数的 Tiling 逻辑统一放在 CPU 主机端于核函数下发前完成，封装为紧凑的 `TilingData` 标量结构体传入设备，既省去数十个 AI Core 标量单元在入口重复执行整数除法与取模的开销，又便于主机端动态裁决实际启动核数与所需工作区字节数。为满足 32 字节物理对齐，主机端以最小对齐块（FP16 下为 16 个元素）为单位向各核分配区间，确保前序核心的起始偏移与长度全部严格对齐，仅将非对齐余数隔离到最后一个尾核的最后一轮尾块循环中。下面的 `compute_spmd_tiling` 函数实现了这一对齐切分策略。

```python
def compute_spmd_tiling(total_elements, num_cores, ub_tile_cap, elem_bytes=2, align_bytes=32):
    """在 CPU 主机端计算满足统一缓冲字节对齐约束的多核切分与单核分块循环参数。"""
    align_elems = align_bytes // elem_bytes
    aligned_tile = (ub_tile_cap // align_elems) * align_elems
    total_blocks = math.ceil(total_elements / align_elems)
    base_blocks = total_blocks // num_cores
    extra_cores = total_blocks % num_cores
    schedules = []
    offset = 0
    for core_id in range(num_cores):
        blocks = base_blocks + (1 if core_id < extra_cores else 0)
        assigned = min(blocks * align_elems, max(0, total_elements - offset))
        full_tiles = assigned // aligned_tile
        tail_elems = assigned % aligned_tile
        schedules.append({
            "core_id": core_id,
            "global_offset": offset,
            "core_len": assigned,
            "tile_cap": aligned_tile,
            "full_tiles": full_tiles,
            "tail_len": tail_elems,
        })
        offset += assigned
    return schedules
```

如前图上半部分所示，对总长 $1005$ 个既不能被核数 $4$ 整除也不能被物理对齐宽度 $16$ 整除的 FP16 元素（单槽上限 128 个元素），总对齐块数为 $\lceil 1005 / 16 \rceil = 63$ 块。前 3 个核心各分得 $16 \times 16 = 256$ 个元素（偏移分别为 $0, 256, 512$，全部严格满足 32 字节对齐，核内恰好循环 2 个 128 满块），3 号尾核分得剩余 237 个元素（核内执行 1 个 128 满块与 1 个 109 尾块），兼顾了多核负载均衡与非对齐边界隔离。

进入单个 AI Core 内部后，每个分块依次流经搬入（`CopyIn`）、计算（`Compute`）、搬出（`CopyOut`）三级流水阶段，每级之间严格通过 `TQue` 的四步原语交互。在 `CopyIn` 阶段，标量单元对输入队列 `VECIN` 调用 `AllocTensor` 申请空闲片上槽位（若槽位全满则令 MTE2 自动等待下游释放事件），发射异步 `DataCopy` 搬入指令后调用 `EnQue` 将张量推入就绪 FIFO 并发出搬入完成事件令牌；在 `Compute` 阶段，向量单元对 `VECIN` 调用 `DeQue` 取出就绪输入（自动插入等待 MTE2 搬入完成事件）并对输出队列 `VECOUT` 调用 `AllocTensor`，完成向量计算后调用 `VECOUT.EnQue` 通知下游写回，随即对已消费完毕的输入块调用 `VECIN.FreeTensor` 归还物理槽位并向 MTE2 发送可覆写事件；在 `CopyOut` 阶段，输出通道调用 `VECOUT.DeQue` 等待算完事件，经 MTE3 写回全局存储后调用 `VECOUT.FreeTensor` 回收输出槽。下面的容量受限队列 `TQue` 与向量乘加（$z = \alpha x + y$）三级流水函数 `run_aicore_axpy_pipeline` 完整呈现了这一执行机制。

```python
class TQue:
    """模拟 Ascend C 中绑定特定逻辑存储位置且容量固定为 buffer_num 的片上缓冲队列。"""

    def __init__(self, position, buffer_num, tile_cap):
        self.position = position
        self.buffer_num = buffer_num
        self.tile_cap = tile_cap
        self.free_pool = deque([0.0] * tile_cap for _ in range(buffer_num))
        self.ready_fifo = deque()

    def alloc_tensor(self):
        if not self.free_pool:
            raise RuntimeError(f"{self.position} 队列无空闲缓冲块，请检查是否存在未释放张量")
        return self.free_pool.popleft()

    def en_que(self, local_buf):
        self.ready_fifo.append(local_buf)

    def de_que(self):
        if not self.ready_fifo:
            raise RuntimeError(f"{self.position} 队列无就绪数据块，出队与入队次数不匹配")
        return self.ready_fifo.popleft()

    def free_tensor(self, local_buf):
        if len(self.free_pool) >= self.buffer_num:
            raise RuntimeError(f"{self.position} 队列重复释放缓冲块")
        self.free_pool.append(local_buf)
```

依托 `TQue` 封装的空闲池与就绪队列，单核流水循环只需按顺序书写搬入、计算与搬出三段逻辑，如下所示。

```python
def run_aicore_axpy_pipeline(x_gm, y_gm, z_gm, alpha, sched, buffer_num=2):
    """单个 AI Core 实例通过搬入、计算、搬出三级队列原语执行一段向量乘加计算。"""
    vec_in_x = TQue("VECIN_X", buffer_num, sched["tile_cap"])
    vec_in_y = TQue("VECIN_Y", buffer_num, sched["tile_cap"])
    vec_out_z = TQue("VECOUT_Z", buffer_num, sched["tile_cap"])

    tile_lengths = [sched["tile_cap"]] * sched["full_tiles"]
    if sched["tail_len"] > 0:
        tile_lengths.append(sched["tail_len"])

    cur_off = sched["global_offset"]
    for cur_len in tile_lengths:
        # 第一阶段搬入，申请空闲片上缓冲并由 MTE2 从全局存储搬入分块
        lx = vec_in_x.alloc_tensor()
        ly = vec_in_y.alloc_tensor()
        lx[:cur_len] = x_gm[cur_off : cur_off + cur_len]
        ly[:cur_len] = y_gm[cur_off : cur_off + cur_len]
        vec_in_x.en_que(lx)
        vec_in_y.en_que(ly)

        # 第二阶段计算，从输入队列出队就绪分块，计算完成后立即归还输入缓冲
        rx = vec_in_x.de_que()
        ry = vec_in_y.de_que()
        lz = vec_out_z.alloc_tensor()
        for i in range(cur_len):
            lz[i] = alpha * rx[i] + ry[i]
        vec_out_z.en_que(lz)
        vec_in_x.free_tensor(rx)
        vec_in_y.free_tensor(ry)

        # 第三阶段搬出，从输出队列出队结果分块并由 MTE3 写回全局存储后归还输出缓冲
        rz = vec_out_z.de_que()
        z_gm[cur_off : cur_off + cur_len] = rz[:cur_len]
        vec_out_z.free_tensor(rz)
        cur_off += cur_len

    assert len(vec_in_x.free_pool) == buffer_num and len(vec_out_z.free_pool) == buffer_num
```

尽管上述单层 `for` 循环在源码中顺序书写三段调用，但在达芬奇核心“标量单元超前派发指令、三条硬件队列异步并行”的微架构下，将队列深度参数 `BUFFER_NUM` 从 1 改为 2 即可在不改动一行循环体的前提下开启双缓冲（double buffering，为同一流水队列配置两块独立片上物理槽位，使搬运引擎与计算引擎在奇偶分块上乒乓交替并行而隐藏传输延迟的软件流水技术），单缓冲与乒乓双缓冲的周期重叠时序对比如下图所示。

![三级流水线在单缓冲隔拍停顿与乒乓双缓冲稳态满载重叠下的硬件队列执行时序对比，4 个等耗时分块由 9 拍压缩至 6 拍。](fig/pingpong_gantt.svg){width=92%}

设单核需处理 $K$ 个等长分块，每个分块的 MTE2 搬入、Vector 计算与 MTE3 搬出均耗时 $t$ 拍。当 `BUFFER_NUM` 取 1（单缓冲）时，`VECIN` 仅有一块物理缓冲槽，第 0 块在第 $t$ 至 $2t$ 拍被 Vector 单元占用计算期间，第 1 块的 `AllocTensor` 必须等到第 $2t$ 拍第 0 块调用 `FreeTensor` 后才能取得该槽，迫使 MTE2 每隔一拍发生停顿，完成 $K$ 个分块共需 $3t + 2(K - 1)t = (2K + 1)t$（$K = 4$ 时为 $9t$；当 $K = 6, t = 10$ 拍时总耗时达 130 拍）。当 `BUFFER_NUM` 取 2（乒乓双缓冲）时，`TPipe` 为每个队列划出槽 A 与槽 B 两块独立空间，第 0 块占用槽 A 在第 $t$ 至 $2t$ 拍执行计算的同时，MTE2 已利用空闲槽 B 并发搬入第 1 块；进入第 $2t$ 至 $3t$ 拍的稳态窗口后，MTE3 写回槽 A 的第 0 块结果、Vector 计算槽 B 的第 1 块数据、MTE2 复用刚腾空的槽 A 搬入第 2 块数据，三条硬件队列实现满载重叠，总耗时降至 $(K + 2)t$（$K = 4$ 时为 $6t$；$K = 6, t = 10$ 拍时由 130 拍降至 80 拍，缩短 38.5%）。在三阶段耗时分别为 $t_{\text{in}}$、$t_{\text{comp}}$、$t_{\text{out}}$ 的一般情形下，双缓冲稳态节拍完全取决于最慢瓶颈阶段 $\max(t_{\text{in}}, t_{\text{comp}}, t_{\text{out}})$，其余两项耗时均被隐藏；工程调优时仅需留意双缓冲使各队列静态占用的 UB 空间翻倍、单块上限 `tile_cap` 相应减半，须保证减半后的块长依然足以发挥 MTE 突发传输效率与 SIMD 向量宽度。

## 孪生调试闭环与单机软硬件栈收束

在多队列异步推进的专用加速器上直接上板排错成本极高。某条尾块越界搬运或漏调 `FreeTensor` 引发的队列耗尽，往往在数十条异步指令之后才表现为整张物理 NPU 加速卡任务超时挂起，而设备侧缺乏精确到 C++ 源码行号的交互式单步断点环境，独占昂贵的共享物理加速卡排错也会拖慢研发迭代。

为此，Ascend C 工具链构建了同一份算子源码在主机模拟域与板卡硬件域双模式编译的 CPU/NPU 孪生调试（twin debugging，先在通用主机进程中精确仿真加速器多核与片上队列状态机以排查功能缺陷，再编译部署至真实加速卡采集微架构时序剖析性能的协同开发方法）。在第一阶段 CPU 域功能调试中，开发者在无物理加速卡的普通主机上链接孪生模拟库，将核函数源码编译为标准用户态程序，由多线程与协程精确模拟数十个并发 AI Core、片上各级缓冲容量边界与 `TQue` 出入队状态机。开发者可直接挂载通用调试器 GDB 单步检视任意分块循环中的 `LocalTensor` 数值，配合 AddressSanitizer 内存越界检测与内置对齐检查器，在数秒内拦截尾块拷贝越界、起始地址违背 32 字节物理对齐、漏调 `FreeTensor` 引发缓冲池死锁以及出入队次数失配等九成以上的逻辑缺陷。通过全部功能断言与双容差数值验证后，再切入第二阶段 NPU 域板卡性能剖析，切换编译器生成真实达芬奇机器码上板运行，借助 Ascend Profiler 采集单核 Scalar、MTE1、MTE2、MTE3、Cube 与 Vector 各条硬件队列的真实指令级甘特图与各级缓冲带宽利用率。若甘特图显示计算队列夹杂空白气泡而 MTE2 持续满载，则针对性启用 `BUFFER_NUM` 为 2 的双缓冲、调大分块长度以提升单次 DMA 突发传输效率，或将相邻逐元素算子融合进同一片上循环消除全局存储往返。

至此，第 7 章自底向上贯通了单机智能计算软硬件栈的完整闭环。7.1 节从算术强度与数据复用出发剖析了脉动阵列、昇腾达芬奇、谷歌 TPU 与现代 GPU 张量核心的微架构，7.2 节阐明了深度学习框架的张量视图、自动微分引擎与块状缓存显存池，7.3 节揭示了机器学习编译器从计算图融合重写到块级中间表示下降的多层编译机制，7.4 节则从矩阵乘、卷积、归约融合、Triton 块级语言、分块注意力与稀疏混合专家核函数一路推演至工业级算子库调度与非 GPU 厂商算子开发。当大模型参数量迈向千亿至万亿规模、训练语料扩展至数十万亿词元、在线推理面临海量并发长上下文请求时，单张乃至单机加速卡的显存容量与算力上限已远不足以独立承载。跨越单机边界，借助高速互连网络、多维分布式并行切分、集合通信与计算重叠以及键值缓存分页调度将成百上千张加速卡协同组织为高吞吐、低延迟、高容错集群系统，正是第 8 章训练与推理系统（8.1 节大模型训练系统、8.2 节推理系统与 8.3 节数据与 AI 应用系统）即将展开的核心议题。

## 参考来源

| 来源 | 文献或文档名称 | 核心技术内容 |
| --- | --- | --- |
| Kerr 等（NVIDIA，2017 年起） | CUTLASS, Fast Linear Algebra in CUDA C++ | 参数化微内核的分层模板解耦、尾声融合抽象与无状态外部工作区设计原则 |
| Chetlur 等（2014 年） | cuDNN, Efficient Primitives for Deep Learning（arXiv 1410.0759） | 深度学习算子库的张量描述符契约、多引擎启发式选择、实测缓存与两阶段工作区协议 |
| 华为昇腾社区（2024 至 2025 年） | 《CANN Ascend C 算子开发指南》与两段式 `aclnn` 算子库技术文档 | AI Core 与 AI CPU 异构分工、`GlobalTensor`/`LocalTensor`/`TPosition`/`TPipe`/`TQue` 抽象、32 字节对齐切分、三级流水双缓冲与孪生调试 |
| Liao 等（Hot Chips 31，2019 年） | DaVinci, A Scalable Architecture for Neural Network Computing | 达芬奇核心 Cube、Vector、Scalar 与 MTE 并行指令队列、四级片上存储与硬件事件同步机理 |
| 智源人工智能研究院（2024 年） | FlagGems, A High-Performance Triton Operator Library for LLMs | 基于块级核函数编程语言构建跨芯片多后端通用算子库与运行时分发缓存机制 |
| 陈云霁等（机械工业出版社，2024 年） | 《智能计算系统》（第 2 版） | 深度学习处理器指令流水编排、片上便笺式存储乒乓双缓冲与自定义算子接入框架的系统验证方法 |
