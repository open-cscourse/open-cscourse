# 显存优化

在一块配备 80 GB 高带宽显存（high-bandwidth memory，简称 HBM，紧邻计算核心封装的多层堆叠高速存储介质）的 H100 加速卡上启动 70 亿（7B）参数语言模型的训练进程，系统尚未来得及执行第一次矩阵乘法，就会以显存不足（out of memory，简称 OOM，设备内存分配器无法满足张量空间请求而异常终止）直接退出。采用主流的混合精度训练（mixed-precision training，前反向主体运算采用低位宽浮点数、关键累加与权重更新保留单精度浮点数的协同机制）搭配自适应矩估计权重衰减优化器（adaptive moment estimation with weight decay，简称 AdamW，为每个参数独立维护梯度一阶与二阶指数移动平均的自适应步长算法）时，每个参数仅常驻状态就需占用 16 字节，70 亿参数合计高达 112 GB。算力不足只会拉长单步耗时，显存超限则令训练根本无法起步。

承接上一小节的分布式数据并行（distributed data parallel，简称 DDP，每张卡持有完整模型副本、处理不同微批样本并在反向阶段归约同步梯度的并行范式），普通数据并行靠增加卡数放大吞吐，却因每张卡都重复存放完整的 112 GB 模型状态而无法缓解单卡容量瓶颈。要把大模型装进有限显存并维持高吞吐，训练系统需依次打通三条路径，先算清前反向动态水位账本并以极小算力重算高显存中间激活，再借助主权重与分块缩放把数据通路压向 16 位及 8 位浮点格式，最后沿数据并行轴切分常驻状态或向主机存储层级卸载。

## 单步显存水位账本与激活重计算

拆解一次训练迭代期间 HBM 里的全部字节，可以按生命周期将其划分为常驻模型状态与动态剩余状态两大类。常驻模型状态由参数、梯度与优化器状态组成，其总量仅由模型参数量 $N$ 与精度配方决定，与输入批大小和序列长度无关。在半精度与单精度结合的 AdamW 标准配方下，每个参数需要存一份 2 字节的半精度工作权重用于前向与反向计算，一份 2 字节的半精度梯度用于反向归约通信，一份 4 字节的单精度浮点数（single-precision floating-point，简称 FP32，采用 32 位二进制表示的 IEEE 754 标准浮点格式）主权重副本用于精确接收微小更新，外加各占 4 字节的 FP32 一阶动量 $m$ 与二阶方差矩 $v$。五项相加恰好等于每参数 16 字节：

$$M_{\text{states}} = (2 + 2 + 4 + 4 + 4) N = 16 N \text{ 字节}$$

工程中若另开跨微批的 FP32 梯度累加缓冲区，每参数还需外加 4 字节（共 $20N$ 字节）。与纯 FP32 训练（4 字节参数、4 字节梯度、8 字节一阶与二阶矩，同样共 $16N$ 字节）对照可见，混合精度本身并不缩减常驻模型状态字节数，其空间与带宽收益体现在减半动态激活与梯度通信量，并解锁低精度硬件单元吞吐。对层数 $L=32$、隐藏维 $h=4096$、注意力头数 $a=32$、词表 $v=128000$ 的典型 7B Transformer，按词嵌入加 $L$ 个标准块（查询键值 $3h^2$、输出 $h^2$ 及前馈两层各 $4h^2$，单层主干 $12h^2$）核算参数量 $N = h v + L(12h^2 + 13h) + 2h \approx 6.97 \times 10^9$，常驻模型状态约 111.5 GB（按 70 亿参数速算即 112 GB）。

除常驻状态外，HBM 还需容纳前向留待反向消费的激活张量、集合通信临时拼接桶、约 1 至 2 GB 的运行时上下文以及缓存分配器碎片。推理仅需两块缓冲区交替覆盖，激活空间为 $O(1)$；训练则受反向模式自动微分（reverse-mode automatic differentiation，正向求值缓存中间结果、再自损失端逆向应用链式法则求导的机制）约束，计算第 $\ell$ 层权重梯度需读取该层前向输入，求激活梯度又依赖非线性算子中间值，故全部 $L$ 层前向激活必须驻留至反向回退到对应层时方能逐层释放。

![7B 模型在序列长 4096 与微批 1 下的单步动态显存水位分解及首步更新台阶。](fig/step_memory_watermark.svg)

观察单步训练的动态水位曲线可以解释现场调试中极为普遍的“首步顺利跑完、第二步突然 OOM”现象。主流框架为节省初始化开销，均采用惰性分配策略：在第 1 步前向与反向期间，优化器尚未执行首次 `optimizer.step()`，一阶矩 $m$ 与二阶矩 $v$ 尚未在 HBM 中开辟物理空间；待第 1 步末尾首次调用更新函数时，这笔高达 $8N$ 字节（若主权重亦在此刻惰性建档则达 $12N$ 字节）的内存瞬间落盘并永久常驻，使第 2 步前向激活在攀升时直接撞上 HBM 容量上限。

要在长序列场景下算准激活峰值，必须逐算子清点单层 Transformer 必须保留的前向中间张量。设序列长度为 $s$、单卡微批量为 $b$、隐藏维度为 $h$、注意力头数为 $a$，在 16 位混合精度下，线性投影输入、层归一化输入、前馈激活函数输入以及残差丢弃掩码等张量的形状均正比于 $s b h$，单层合计占用 $34 s b h$ 字节；而在未做算子融合的标准自注意力实现中，$Q K^\top$ 分数矩阵（$2 a s^2 b$ 字节）、归一化概率矩阵（$2 a s^2 b$ 字节）以及注意力丢弃掩码（$a s^2 b$ 字节）三项中间结果随序列长度呈平方增长，单层合计占用 $5 a s^2 b$ 字节[^814-korthikanti-2023]。将 $L$ 层累加，总激活显存的精确核算式为：

$$M_{\text{act}} = L \cdot s b h \left(34 + \frac{5 a s}{h}\right) \text{ 字节}$$

将前文 7B 模型（$L=32, h=4096, a=32$）与微批量 $b=1$ 代入上式，当序列长度 $s=1024$ 时激活仅占 9.9 GB；当 $s$ 增至 $4096$ 时，括号内二次项系数 $5 a s / h$ 达到 160，远超线性项常数 34，总激活显存跃升至 104.2 GB，与常驻模型状态旗鼓相当；当 $s$ 进一步扩展到 $8192$ 时，激活显存达到 380.1 GB，彻底主导了整机的存储瓶颈。

压低激活显存的第一道防线是梯度累积（gradient accumulation，将全局数据批拆成多个串行微批依次前反向并累加梯度、最后统一更新权重的调度方法）。因激活在每个微批反向结束时即可释放，拆成 $G$ 个微批即可令峰值激活按 $1/G$ 线性下降，代价是单次矩阵乘批维度缩小且微批串行。当微批量 $b=1$ 仍放不下长序列激活时，就需引入以算力换空间的激活重计算（activation recomputation，又称梯度检查点 gradient checkpointing，前向时主动丢弃部分中间激活、反向需要时从最近保存的边界检查点重跑局部前向予以恢复的技术）。

全层检查点重计算在前向穿过每层时丢弃块内全部中间态，仅在层边界存一个 $(b, s, h)$ 半精度输入（每层 $2 s b h$ 字节），反向回退至该层时重跑单层前向并即刻释放。更一般地每隔 $K$ 层设检查点，检查点占 $O(L/K)$、单段工作区占 $O(K)$，取 $K = \sqrt{L}$ 即得 $O(\sqrt{L})$ 亚线性空间。由于单层反向计算量约为前向的 2 倍，标准单步含 1 份前向加 2 份反向共 3 份算力，全层重算多跑 1 份完整前向，理论浮点运算量固定增加 $1/3$（实测耗时常增 30% 至 40%）。评测时需据此区分硬件浮点利用率（hardware FLOPS utilization，简称 HFU，将重算额外浮点指令一并计入分子的实测吞吐占比）与模型浮点利用率（model FLOPS utilization，简称 MFU，仅计单次前反向必需最小浮点运算量与硬件峰值之比），横向比较训练速度应以剔除重算开销的 MFU 为准。

仔细审视单层激活公式中的两类组成项，可以找到远比全层重计算划算的选择性激活重计算（selective activation recomputation，按“单位激活字节对应的重算浮点代价”对层内算子分级，只丢弃占显存极多而重算极便宜的中间项、保留高算力矩阵乘输出的细粒度重算策略）[^814-korthikanti-2023]。单层线性投影贡献了 $24 b s h^2$ 次浮点运算，输出却只占 $34 s b h$ 字节中的一部分；自注意力核心的 $Q K^\top$ 与概率乘 $V$ 两次批量矩阵乘总共只需 $4 b s^2 h$ 次浮点运算，产生的中间激活却高达 $5 a s^2 b$ 字节。丢弃这笔二次方注意力中间项并在反向时在线重算，恰与第 7 章介绍的 FlashAttention 片上分块融合重算机制完全契合。下面的核算函数精确量化了不重计算、选择性重计算与全层检查点三种模式在任意模型规格下的空间与算力账本：

```python
def estimate_activation_bytes(
    spec: TransformerSpec,
    seq_len: int,
    micro_batch: int,
    mode: str = "none",
) -> tuple[int, float]:
    """返回激活显存字节数与相对单步训练（1 前向 + 2 反向）的额外浮点计算比例。"""
    s, b, h, a, layers = seq_len, micro_batch, spec.hidden, spec.heads, spec.layers
    linear_term = 34 * s * b * h
    attn_term = 5 * a * (s ** 2) * b
    layer_full = linear_term + attn_term

    # 单层前向主要浮点运算量：线性投影 24*b*s*h^2，自注意力核心 4*b*s^2*h
    fwd_flops = 24 * b * s * (h ** 2) + 4 * b * (s ** 2) * h
    step_flops = 3.0 * fwd_flops

    if mode == "none":
        return layers * layer_full, 0.0
    if mode == "selective":
        # 丢弃 5*a*s^2*b 注意力中间项，反向时仅重算 QK^T 与 PV 两次批量矩阵乘
        extra_ratio = (4 * b * (s ** 2) * h) / step_flops
        return layers * linear_term, extra_ratio
    if mode == "full":
        # 每层边界仅存 2*s*b*h 半精度输入，反向时单层工作区搭配注意力核心在线重算
        boundary_checkpoints = layers * (2 * s * b * h)
        working_layer = linear_term
        extra_ratio = fwd_flops / step_flops
        return boundary_checkpoints + working_layer, extra_ratio
    raise ValueError(f"未知重计算模式: {mode}")
```

将 7B 模型（$s=4096, b=1$）代入该函数，选择性重计算用 4.8% 的额外浮点运算就将激活显存从 104.2 GB 压降至 18.3 GB，削减幅度达 82.5%（对于 $h=12288, s=2048$ 的 175B 模型，同样机制仅多花 2.7% 算力即可省去 70% 激活显存）；而全层检查点虽然能把激活进一步压到 1.6 GB，却要付出 33.3% 的额外算力代价。工程上使用 `torch.utils.checkpoint` 实现重计算时，还必须确保前向与重算两次经过随机丢弃算子时保存并恢复相同的伪随机数发生器状态，否则反向梯度将偏离真实前向子图。

![单层激活去留策略与 7B 模型在三种重计算模式下的显存峰值及额外算力对比。](fig/recompute_tradeoff.svg)

## 混合精度训练与主权重数值防护

激活重计算之所以能以 $2 s b h$ 字节为单位轻巧落盘，前提是前反向主干张量已经从 32 位缩减到了 16 位。现代加速器的张量核心（Tensor Core，专为低精度小矩阵乘累加设计的硬件阵列计算单元）在低位宽格式上提供了成倍跃升的计算吞吐与访存效率：以 A100 为例，标准 CUDA 核心的 FP32 峰值算力为 19.5 TFLOPS，张量核心在张量浮点数（tensor float 32，简称 TF32，保持 8 位指数与 FP32 一致、将尾数截断为 10 位送入乘法器并以 FP32 累加的 19 位内部运算格式）下升至 156 TFLOPS，而在 16 位浮点格式下达到 312 TFLOPS，整整高出 16 倍。到了 H100 与 Blackwell 架构，8 位浮点数（8-bit floating-point，简称 FP8，将符号、指数与尾数压缩进单个字节的超低位宽浮点格式）的通用矩阵乘法（general matrix multiplication，简称 GEMM，深度学习中线性投影与全连接层的核心矩阵乘加运算）峰值吞吐又在 16 位基础上再翻一倍。

当总位宽从 32 位减半到 16 位乃至再减半到 8 位时，有限的比特必须在决定动态范围的指数位与决定相对精度的尾数位之间做出取舍：

| 浮点格式 | 总位宽 | 符号位 | 指数位 | 尾数位 | 最大正有限值 | 最小正规正数 | 机器精度 $\varepsilon$ |
| --- | --- | --- | --- | --- | --- | --- | --- |
| FP32 | 32 | 1 | 8 | 23 | $3.40 \times 10^{38}$ | $1.18 \times 10^{-38}$ | $1.19 \times 10^{-7}$ |
| FP16 | 16 | 1 | 5 | 10 | $65504$ | $6.10 \times 10^{-5}$ | $9.77 \times 10^{-4}$ |
| BF16 | 16 | 1 | 8 | 7 | $3.40 \times 10^{38}$ | $1.18 \times 10^{-38}$ | $7.81 \times 10^{-3}$ |
| TF32 | 19 | 1 | 8 | 10 | $3.40 \times 10^{38}$ | $1.18 \times 10^{-38}$ | $9.77 \times 10^{-4}$ |
| FP8 E4M3 | 8 | 1 | 4 | 3 | $448$ | $1.56 \times 10^{-2}$ | $0.125$ |
| FP8 E5M2 | 8 | 1 | 5 | 2 | $57344$ | $6.10 \times 10^{-5}$ | $0.25$ |

表中机器精度 $\varepsilon$ 定义为数值 $1.0$ 与大于 $1.0$ 的下一个可表示浮点数之差。早期半精度浮点数（half-precision floating-point，简称 FP16，遵循 IEEE 754 标准的 1 位符号、5 位指数、10 位尾数格式）把 10 个比特分给尾数，分辨率尚可，但 5 位指数使其正规数动态范围仅覆盖 $6.10 \times 10^{-5}$ 至 $65504$（计入次正规数最低也只能触及 $5.96 \times 10^{-8}$）。大模型训练中后期的激活梯度直方图普遍集中在 $10^{-9}$ 至 $10^{-5}$ 区间，若直接用 FP16 承载反向传播，绝大多数梯度会直接下溢归零，导致网络停止收敛。

要令 FP16 稳定收敛，必须配齐动态损失缩放（dynamic loss scaling，反向前将标量损失乘以大倍数 $S$ 把全网梯度平移进 FP16 有效窗口、更新前再于 FP32 除以 $S$ 还原真实梯度的自适应数值保护算法）[^814-micikevicius-2018]。损失放大 $S$ 倍会由链式法则同步放大每层梯度。动态缩放器（如 PyTorch 自动混合精度 automatic mixed precision，简称 AMP 中的 `GradScaler`）常以 $S = 2^{16}$ 起步，每步反缩放时检查梯度是否含无穷大或非数（Inf 或 NaN），一旦检出上溢便跳过本次 `optimizer.step()` 并将 $S$ 减半，若连续稳定运行预设步数（如 2000 步）无溢出则将 $S$ 翻倍。

为免除损失缩放的跳步开销，脑浮点数（brain floating-point，简称 BF16，1 位符号、8 位指数、7 位尾数的 16 位格式）保留了与 FP32 相同的 8 位指数，动态范围横跨 $10^{-38}$ 至 $10^{38}$，梯度几乎不下溢，无需损失缩放即可直接训练。然而 BF16 尾数仅剩 7 位，机器精度退化至 $\varepsilon = 2^{-7} = 7.8125 \times 10^{-3}$，这也决定了混合精度无论采用 FP16 还是 BF16 都绝不能省去 4 字节 FP32 主权重副本与 FP32 累加器。

![五种浮点格式的位宽分配对比及 FP32 主权重防止微小更新被舍入吞没的闭环通路。](fig/float_formats_master_weight.svg)

考察一个量级在 $w = 1.0$ 附近的模型权重。在 BF16 表示下，$[1.0, 2.0)$ 区间内相邻两个可表示数的间隔高达 $2^{-7} = 0.0078125$。按照 IEEE 754 最近偶数舍入规则，只要单步参数更新量 $|\eta \cdot g|$ 小于半个间隔（即 $2^{-8} \approx 3.91 \times 10^{-3}$），在纯 BF16 权重上直接执行加法 $w - \eta g$ 就会发生“舍入吞没”，相加结果被原封不动地舍入回原来的 $w$。大模型训练中学习率 $\eta$ 通常在 $10^{-4}$ 至 $3 \times 10^{-4}$ 之间，乘上归一化后的更新步长往往落在 $10^{-5}$ 至 $10^{-4}$ 量级，若无 FP32 主权重（其在 $1.0$ 附近的分辨间隔精细至 $1.19 \times 10^{-7}$）持续累积这些微小步长并在每步前向之前下转型投射出新的 BF16 工作权重，训练就会在局部彻底停滞。同样的吞没效应还会发生在跨数十个微批的梯度累积环节：若直接在 BF16 的 `.grad` 张量上原地累加微批梯度，后续微批的小梯度会被先期累加出的较大梯度和吞没，因此严谨的训练框架会为参数额外挂载 FP32 梯度累加缓冲区。下面的纯标准库仿真代码直观复现了纯 BF16 舍入吞没与动态损失缩放的状态转移机制：

```python
def simulate_master_weight_updates(
    init_w: float,
    lr: float,
    grad: float,
    steps: int,
) -> tuple[float, float]:
    """对比纯 BF16 原地更新与保留 FP32 主权重副本更新在微小步长下的数值轨迹。"""
    w_pure_bf16 = bf16_round(init_w)
    w_master_fp32 = float(init_w)

    for _ in range(steps):
        g_bf16 = bf16_round(grad)
        w_pure_bf16 = bf16_round(w_pure_bf16 - lr * g_bf16)
        w_master_fp32 = w_master_fp32 - lr * float(g_bf16)

    return w_pure_bf16, bf16_round(w_master_fp32)


class DynamicLossScaler:
    """FP16 动态损失缩放状态机：检测溢出自动跳过更新并退避，连续稳定后倍增缩放因子。"""

    def __init__(self, init_scale: float = 65536.0, growth_interval: int = 2000) -> None:
        self.scale = init_scale
        self.growth_interval = growth_interval
        self.clean_steps = 0

    def step_with_fp16_grad(self, w_master: float, raw_grad: float, lr: float) -> tuple[float, bool]:
        scaled_grad_fp16 = fp16_round(raw_grad * self.scale)
        if not math.isfinite(scaled_grad_fp16):
            self.scale = max(1.0, self.scale * 0.5)
            self.clean_steps = 0
            return w_master, False

        unscaled_grad_fp32 = float(scaled_grad_fp16) / self.scale
        new_w = w_master - lr * unscaled_grad_fp32
        self.clean_steps += 1
        if self.clean_steps >= self.growth_interval:
            self.scale *= 2.0
            self.clean_steps = 0
        return new_w, True
```

给定初始权重 $1.0$、学习率 $10^{-3}$ 与梯度 $0.5$（单步理论更新 $-5 \times 10^{-4}$），连续执行 1000 步后，纯 BF16 权重始终停留在 $1.0$ 纹丝不动，而维护 FP32 主权重再下转型输出的 BF16 权重则准确抵达 $0.5$。与此配套，硬件张量核心在执行 16 位矩阵乘时内部一律采用 FP32 累加器，框架层的 `autocast` 上下文也会将对数值敏感的层归一化、指数归一化（softmax）及交叉熵损失函数自动保留在 FP32 执行，在算子、梯度累加与主权重三个层级共同筑起混合精度的数值防线。

## 分块细粒度 FP8 训练与高精度主累加

进入 Hopper 与 Blackwell 硬件代际后，将线性层的前向（Fprop）、激活梯度（Dgrad）与权重梯度（Wgrad）三类核心 GEMM 进一步压至 8 位浮点格式成为翻倍算力吞吐、减半激活容量的关键突破口。8 个比特无法像 BF16 那样同时兼顾范围与分辨率，工业界由此确立了按前反向分工的混合 FP8 格式标准：前向传播的权重与激活数值分布相对集中、对量化舍入误差更敏感，采用 4 位指数与 3 位尾数的 E4M3 格式（最大可表示正数 448，在 $[1, 2)$ 区间内可表示 8 个离散刻度）；反向传播的激活梯度跨越更多数量级，采用 5 位指数与 2 位尾数的 E5M2 格式（最大可表示正数 57344，动态范围对齐 FP16）。

由于 E4M3 的正规数动态范围仅有 $448 / 2^{-6} = 28672$（不足四个半数量级），FP16 时代全网共用一个全局缩放因子的做法彻底失效。不同层、不同张量的幅值差异远超四个数量级，必须为每个张量独立配备缩放因子 $s = \max|x| / 448$，将原始值除以此因子后再舍入到 FP8 网格。为避免在当前步量化之前先对整张大张量做一次高开销的全局最大值读写扫描，NVIDIA Transformer Engine 提出了延迟缩放（delayed scaling，利用过去若干训练步记录的历史绝对值最大值窗口推算当前步量化缩放因子、省去当步额外全张量扫描的流水量化策略）：算子在上一轮读取张量时顺带统计当步最大幅值存入历史队列，下一步直接取历史窗口最大值计算缩放因子，并在分布式数据并行组内定期归约同步该最大值以防各卡量化尺度漂移。

然而，在百亿至千亿参数大模型预训练中，Transformer 隐藏层会自发涌现出少量幅值高出常规通道数百至数千倍的“离群通道”（activation outliers）。在整张量共享单一缩放因子的粗粒度方案下，只要张量内出现一个幅值达 800 的离群元素，整张张量的缩放因子就被迫拉高，导致其余数万个幅值在 $0.01$ 附近的常规激活全部被挤压进 E4M3 的次正规数区乃至直接下溢为零，引发训练中后期损失突跳发散。

![DeepSeek-V3 分块细粒度 FP8 在线缩放与 CUDA 核心 FP32 主累加器协同的数据通路。](fig/fp8_block_scaling.svg)

DeepSeek-V3 在超大规模预训练中验证的解法是将量化粒度从“整张量”下沉至片上可在线完成的“分块细粒度缩放”（block-wise fine-grained scaling，将激活按 $1 \times 128$ 连续通道条带、将权重按 $128 \times 128$ 二维子块独立计算在线最大幅值与缩放因子，把离群值的破坏半径严格隔离在单个微小子块内的量化架构）[^814-deepseek-2024]。因为 128 个连续元素恰好可以装入单个线程束的片上寄存器内一遍扫出局部最大值并立即量化，在线缩放无需额外往返 HBM，从而消除了延迟缩放在损失尖峰步因历史窗口滞后导致的截断失真。与此同时，Hopper 架构 FP8 张量核心内部的部分和累加器仅有 14 位小数有效精度（低于完整 FP32 的 23 位尾数），连续累加数千个内积项会产生明显的系统性偏差；分块通路顺势每做完 128 个元素的张量核心微块内积，就把局部结果导出至标准 CUDA 核心，乘回激活条带与权重子块的联合缩放因子后累加进真正的 FP32 主累加器。Blackwell 架构推出的微缩放格式 MXFP8 则更进一步，将每 32 个元素共享一个 8 位幂次缩放因子的微块逻辑直接固化进了第五代张量核心硬件。下面的函数定量对比了存在单个离群尖峰时整张量缩放与 $1 \times 128$ 分块缩放的还原均方根误差：

```python
def fp8_quant_dequant_rmse(values: list[float], block_size: int) -> float:
    """对比整张量缩放（block_size=len(values)）与分块细粒度缩放（如 1x128）的均方根误差。"""
    n = len(values)
    sq_err = 0.0
    for start in range(0, n, block_size):
        tile = values[start : start + block_size]
        amax = max((abs(x) for x in tile), default=0.0)
        scale = (amax / 448.0) if amax > 0.0 else 1.0
        for x in tile:
            q = quantize_e4m3_value(x / scale)
            recon = q * scale
            sq_err += (x - recon) ** 2
    return math.sqrt(sq_err / n)
```

在隐藏维 $h=4096$、含 8 个词元的激活切片中注入单个离群值后，$1 \times 128$ 分块缩放将整体量化均方根误差压低至整张量缩放的四分之一以下。在常驻显存账本上，不同 FP8 训练框架的取舍同样清晰：若如默认 Transformer Engine 那样仅把 GEMM 输入临时量化为 FP8，而常驻权重、梯度与优化器状态仍按标准混合精度存放，每参数常驻显存依旧是 16 字节，换取的是翻倍的矩阵乘速度与减半的暂存激活；若如 DeepSeek-V3 将常驻工作权重存为 FP8（1 字节）、梯度与一阶及二阶矩采用 BF16（$2+2+2$ 字节）并配合 FP32 主权重与累加缓冲，每参数常驻状态可降至约 15 字节；更激进的 FP8-LM 方案把一阶矩与工作梯度也压至 FP8 并用半精度主权重配合分块缩放，可将常驻账本压至每参数 9 至 10 字节，但对学习率与数值监控的要求也随之大幅提高。

## 零冗余优化器三阶段与全分片数据并行

即便开启选择性激活重计算与混合精度把 7B 模型的激活压到了 18.3 GB，单卡仍横亘着那笔 112 GB 的常驻模型状态。回到 8.1.3 节的标准 DDP 集群：假设我们手握 8 张 80 GB H100，总 HBM 容量高达 640 GB，标准 DDP 却让 8 张卡各自保存一模一样的 112 GB 模型状态副本，8 张卡同时在第一步之前触发 OOM。这种设计里蕴含着显而易见的结构性浪费：既然 8 张卡在每步更新后持有的模型状态完全相同，集群根本没有必要存储 8 份冗余拷贝。

零冗余优化器（zero redundancy optimizer，简称 ZeRO，将各数据并行进程重复持有的优化器状态、梯度与参数沿数据并行轴切为互不重叠的 $1/P$ 分片、仅在计算时按需通信重构的显存消除架构）专为根除此类冗余而设计[^814-rajbhandari-2020]。需先明确，ZeRO 只能切分模型状态而无法切分激活，因为数据并行的 $P$ 张卡在同一步分别处理不同微批样本，各卡激活彼此不同，无跨卡冗余可消。同时回顾 8.1.2 节的通信恒等式，环形或树形拓扑下对 $N$ 个元素做全归约（all-reduce，跨全体进程求和并分发完整结果），在物理上等价于先做一次归约散播（reduce-scatter，切块求和使第 $r$ 号进程仅收第 $r$ 块归约和，每卡传输 $\frac{P-1}{P} N \approx N$ 个元素），再做一次全收集（all-gather，各进程广播 $1/P$ 分片拼回完整张量，每卡同样传输约 $N$ 个元素），合计通信量恰为 $2 \frac{P-1}{P} N \approx 2N$ 个参数元素（半精度下即约 $4N$ 字节）。

![DDP 与 ZeRO 三个阶段在单张数据并行卡上的常驻状态切分比例、内存公式及通信量对比。](fig/zero_stages_sharding.svg)

沿着 $16N$ 字节常驻账本中体积从大到小、使用频率从低到高的次序，ZeRO 分三个阶段逐步推进切分：

第一阶段 ZeRO-1 仅切分占总账本四分之三的优化器状态（FP32 主权重 $4N$ 加一阶矩 $4N$ 加二阶矩 $4N$，合计 $12N$ 字节），而让每张卡继续保留完整的半精度参数（$2N$ 字节）与半精度梯度（$2N$ 字节），每卡常驻显存降至 $4N + 12N / P$ 字节。单步执行流十分顺畅：各卡利用本地完整参数独立完成前向与反向传播，算出完整本地梯度；随后不再做全归约，改为对梯度执行一次归约散播，使第 $r$ 号卡仅接收自己负责的那 $1/P$ 分片的平均梯度（通信量约 $N$ 个元素）；各卡用本地持有的 $1/P$ 优化器状态原地更新对应的 $1/P$ 主权重并下转型为半精度参数；最后全体进程对更新后的半精度参数执行一次全收集补齐完整权重（通信量约 $N$ 个元素）。一进一出总通信元素量仍为 $2N$，与标准 DDP 字节数分毫不差，8 卡训练 7B 模型时单卡常驻显存即从 112 GB 直降至 $28 + 84/8 = 38.5$ GB。

第二阶段 ZeRO-2 进一步把半精度梯度（$2N$ 字节）纳入切分，每卡常驻显存降至 $2N + 14N / P$ 字节。反向传播每算完一层或凑满一个梯度桶，立即发起异步归约散播并即刻释放非本地的 $(P-1)/P$ 梯度空间。整步归约散播梯度（约 $N$）加步末全收集参数（约 $N$）的总通信量依然是 $2N$，未多传一个字节。8 卡训练 7B 模型时，ZeRO-2 将常驻显存压到 $14 + 98/8 = 26.25$ GB，叠加上文选择性重计算后的 18.3 GB 激活与数 GB 通信桶余量，峰值低于 50 GB，单机 8 卡即可全速运行。正因 ZeRO-2 相对 ZeRO-1 零额外通信却额外腾出梯度空间，工程上只要启用分片都会直接从 ZeRO-2 起步。

当模型规模迈向 70B（仅半精度参数一项就达 140 GB，单张 80 GB 卡连 $2N$ 参数副本都装不下）时，就必须启用第三阶段 ZeRO-3，在 PyTorch 生态中对应的原生实现即为全分片数据并行（fully sharded data parallel，简称 FSDP，将参数、梯度与优化器状态全部按 $1/P$ 切分常驻、在每层前向与反向计算前动态全收集参数并在算完后即刻释放非本地分片的并行框架）。在 ZeRO-3 / FSDP 下，单卡常驻模型状态彻底实现线性缩放，降至 $16N / P$ 字节（64 卡训练 70B 模型时，每卡常驻模型状态仅需 $1120 / 64 = 17.5$ GB）：

| 并行模式 | 切分对象 | 每卡常驻显存（字节） | 7B 模型（$P=8$） | 70B 模型（$P=64$） | 单步通信元素量 |
| --- | --- | --- | --- | --- | --- |
| 标准 DDP | 不切分 | $16N$ | $112.0$ GB | $1120.0$ GB | $2N$ |
| ZeRO-1 | 优化器状态 | $4N + 12N/P$ | $38.5$ GB | $298.8$ GB | $2N$ |
| ZeRO-2 | 优化器状态 + 梯度 | $2N + 14N/P$ | $26.3$ GB | $155.3$ GB | $2N$ |
| ZeRO-3 / FSDP | 优化器状态 + 梯度 + 参数 | $16N/P$ | $14.0$ GB | $17.5$ GB | $3N$ |

空间彻底线性摊薄的代价是单步总通信量从 $2N$ 上升到了 $3N$（增加 50%）：前向传播逐层推进时，进入第 $\ell$ 层前必须先执行一次全收集拼出该层完整半精度权重，前向算完立即释放非本地分片以腾出空间给后续层（全网前向累计全收集通信量约 $N$）；反向传播逆序回退到第 $\ell$ 层时，由于前向拼出的权重早已释放，必须再次执行全收集取回该层完整参数以计算激活梯度与权重梯度（全网反向累计全收集通信量约 $N$），算完该层本地梯度后再发起归约散播并同时释放参数与非本地梯度（全网归约散播通信量约 $N$）；优化器步则纯在本地 $1/P$ 分片上闭环完成，不再需要步末参数全收集。下面的多进程分片步进仿真核对了四个阶段更新结果的逐位一致性以及显存和通信量的精确比例：

```python
    if stage == 0:
        # DDP：全归约梯度（等价于归约散播 + 全收集，通信量 2 * (P-1)/P * N）
        comm_elems += 2.0 * total_params * ring_factor
        resident = 16 * total_params
        peak_extra = 0
    elif stage == 1:
        # ZeRO-1：梯度归约散播（N * (P-1)/P）+ 更新后半精度参数全收集（N * (P-1)/P）
        comm_elems += 2.0 * total_params * ring_factor
        resident = 4 * total_params + (12 * total_params) // dp_degree
        peak_extra = 0
    elif stage == 2:
        # ZeRO-2：逐层归约散播梯度并即刻释放非本地梯度分片 + 更新后参数全收集
        comm_elems += 2.0 * total_params * ring_factor
        resident = 2 * total_params + (14 * total_params) // dp_degree
        peak_extra = 2 * layer_size
    elif stage == 3:
        # ZeRO-3：反向逐层归约散播梯度，本地直接更新参数分片，无需步末参数全收集
        comm_elems += total_params * ring_factor
        resident = (16 * total_params) // dp_degree
        peak_extra = 2 * layer_size
```

单看 $3N$ 与 $2N$ 的比值还不足以刻画 FSDP 的性能脾气。FSDP 把原本在反向阶段做大桶合并的集合通信，打碎成了每层前向一次、每层反向两次的细碎层间同步。若在单条执行流上串行等待每次全收集落地再启动矩阵乘，全部 $3N$ 通信耗时都会直接暴露在关键路径上。FSDP 得以在生产集群跑出高吞吐的核心机制是双流异步预取重叠：运行时开辟独立的计算流与通信流，当计算流正在执行第 $\ell$ 层矩阵乘时，通信流并行发起第 $\ell+1$ 层参数的全收集（反向时则并行预取第 $\ell-1$ 层参数并散播第 $\ell+1$ 层刚产出的梯度）。这样在任意时刻，显存工作区中至多只需同时暂存“当前正在计算的一层”与“正在后台预取的下一层”共两份单层完整权重，既守住了低峰值水位，又把通信延迟藏进了计算阴影之后。

![FSDP 利用独立通信流与计算流实现前向按层预取全收集及反向归约散播重叠的执行时间线。](fig/fsdp_dual_stream_overlap.svg)

推导单层全收集能否被同层计算完全掩盖的定量不等式，能够直接指导集群批大小与包裹粒度的调优。设单个 Transformer 块作为一次 FSDP 包裹单元（`transformer_auto_wrap_policy` 的行业标准粒度：包得过细如逐个线性层会令集合通信启动次数翻数倍、受制于固定握手延迟；包得过粗如数层合包则会抬高临时重构的工作区显存峰值），块内参数量约为 $12 h^2$（24$h^2$ 半精度字节），单卡每步处理 $s \cdot b$ 个词元。前向经过该块的矩阵乘浮点运算量约为 $24 s b h^2$，在有效算力为 $F_{\text{eff}}$ 的卡上耗时 $t_{\text{comp}} = 24 s b h^2 / F_{\text{eff}}$；全收集该块半精度参数需跨网传输约 $24 h^2 \cdot \frac{P-1}{P}$ 字节，在单卡有效互联带宽为 $B_{\text{eff}}$ 的网络上耗时 $t_{\text{comm}} \approx 24 h^2 / B_{\text{eff}}$。参数尺寸 $24 h^2$ 在比值中恰好上下约去，得到极其简洁的重叠判据：

$$\frac{t_{\text{comm}}}{t_{\text{comp}}} \approx \frac{F_{\text{eff}} / B_{\text{eff}}}{s \cdot b} \le 1 \implies s \cdot b \ge \frac{F_{\text{eff}}}{B_{\text{eff}}}$$

上式右端 $F_{\text{eff}} / B_{\text{eff}}$ 为硬件算力带宽比（例如 H100 实测有效算力按 600 TFLOPS 计，机内 400 GB/s NVLink 下约为 1500 词元/字节，跨机 25 GB/s 网络下陡增至 24000 词元/字节）。由此可见，单卡单步处理的词元总数 $s \cdot b$ 必须大于硬件算力带宽比，FSDP 的按层全收集才能被计算完全遮蔽。一旦跨多机将数百张卡拉进单一扁平 FSDP 组，每次全收集都需跨越慢速机间链路，微批稍小便会退化为机间带宽受限的等待过程。

针对机内高速互联与机间慢速网络的带宽断层，PyTorch FSDP 提供了 `HYBRID_SHARD` 模式，即混合分片数据并行（hybrid sharded data parallel，简称 HSDP，将集群划分为节点内与节点间两层进程组、仅在节点内高带宽 NVLink 域执行 FSDP 全分片而在节点间低带宽网络域对同号分片执行标准 DDP 梯度全归约的层次化拓扑并行方案）。以两台 4 卡（或生产中常见的多台 8 卡）服务器为例，每台机器内部构成一个独立完整的 FSDP 分片组，前向与反向每层高频触发的参数全收集和梯度归约散播全部封闭在每秒数百 GB 的机内 NVLink 总线上完成；待整个反向传播推进完毕，不同节点上持有相同分片编号的卡（如各节点的 0 号卡均持有第 0 号分片）组成外层副本组，跨机间网络仅对各自那 $1/P_{\text{intra}}$ 大小的梯度分片做一次低频全归约。HSDP 牺牲了跨节点继续摊薄常驻显存的极限倍率（单机 8 卡分片已将 7B 常驻状态压至 14 GB，足以装入 80 GB 显存），换回了把高频细碎通信彻底隔离在机间窄带网络之外的高扩展效率。

![混合分片数据并行（HSDP）将高频分片通信封闭于节点内 NVLink 域、跨节点仅做低频分片全归约。](fig/hsdp_topology.svg)

## 跨存储层级卸载与显存优化启用次序

在切分完常驻模型状态后，ZeRO 体系还针对动态剩余状态补充了三项统称为 ZeRO-R 的工程治理手段：其一是固定容量的恒定通信缓冲区，避免临时拼接桶随模型参数量线性膨胀；其二是按张量生命周期分类预分配的内存碎片整理池，消除长寿命激活检查点与短寿命算子工作区交错释放造成的外部碎片；其三是与后续张量并行配合的分区激活检查点，将原本在张量并行组内各卡重复保存的层边界输入检查点也按并行度切开，重算前通过一次轻量机内全收集恢复。

当研发团队面临卡数极端受限的场景（例如仅有一台 4 卡甚至单卡工作站却必须微调或验证数十亿至百亿参数模型），即便把 FSDP 开到满编，切分后的常驻状态加上单层重构峰值仍然超出总 HBM 容量。此时唯一的物理出路是突破加速卡边界，启用显存卸载（memory offloading，将暂时不参与当前算子运算的优化器状态、梯度、参数或激活检查点迁往容量高出一个数量级的主机内存 DRAM 乃至本地高速固态硬盘、把异构存储介质纳入统一训练调度的容量扩展技术）。

以经典的 ZeRO-Offload 与 ZeRO-Infinity 为代表[^814-rajbhandari-2021]，卸载架构必须围绕外设组件互连高速总线（peripheral component interconnect express，简称 PCIe，连接主机处理器内存与外部加速卡的标准串行高速扩展总线，PCIe 4.0 与 5.0 单卡双向单向有效带宽通常仅为 32 至 64 GB/s，不足 HBM 内部 3.35 TB/s 带宽的五十分之一）以及非易失性内存主机控制器接口规范固态硬盘（non-volatile memory express，简称 NVMe，通过 PCIe 总线直连的低延迟高并发固态存储协议）的严苛带宽约束来划分计算与数据归属。前向与反向矩阵乘法的计算复杂度为 $O(N \cdot s \cdot b)$，必须留在高算力的 GPU 上执行；而 AdamW 参数更新步遍历一次参数与矩状态的计算复杂度仅为 $O(N)$，与序列长度和批大小无关，完全可以连同体积最大的 $12N$ 字节 FP32 主权重与一阶、二阶矩一起下放到容量充裕的主机 DRAM，由多核 CPU 原地执行向量化更新。这样在反向传播期间，GPU 每算完一桶半精度梯度就经 PCIe 异步流式回传给主机，CPU 侧更新完主权重后再将 $2N$ 字节的新半精度参数推回 GPU，单步跨 PCIe 双向搬运的数据总量被压缩至理论下界 $4N$ 字节。多卡联合卸载时，配合 ZeRO-2 分片让 $P$ 张卡各自经由独立 PCIe 通道向主机卸载属于自己的 $1/P$ 状态并由多路 CPU 并行更新，集群聚合有效卸载带宽便能随数据并行度 $P$ 线性倍增（ZeRO-Infinity 将同一“以带宽为中心的分片”思想进一步延伸至多盘 NVMe 异步锁页内存流水线）。

卸载能否维持可接受的硬件吞吐，完全取决于被卸载对象在单次迭代中的算术强度（arithmetic intensity，单次完整前反向迭代的总浮点运算量与该对象跨慢速总线往返搬运总字节数之比）。单步训练总浮点运算量约为 $6 N s b$（前向 $2 N s b$ 加反向 $4 N s b$）。若卸载优化器状态或触发跨 PCIe 的参数与梯度往返（每次更新搬运 $4N$ 至 $16N$ 字节），其算术强度正比于单卡单步词元数 $s \cdot b$：当单卡批大小很小时（例如 $b=1, s=1024$），算术强度仅为数百 FLOPs/Byte，远低于 H100 算力（989 TFLOPS）与 PCIe 4.0 带宽（32 GB/s）之比（超过 30000 FLOPs/Byte），而且优化器更新发生在反向结束与下步前向开始之间的同步屏障处，难以与本步计算完全重叠，必然导致 GPU 长时间空转等待 PCIe 传输；只有通过大量梯度累积步把全局批拉大、摊薄每步优化器搬运频次，或者仅卸载算术强度正比于隐藏维 $h$ 的层间激活检查点（单层计算 $24 s b h^2$ 除以搬运 $4 s b h$ 字节，算术强度高达 $6h \approx 24576$ FLOPs/Byte，仅需数 GB/s 带宽即可完全隐藏），卸载才不会严重拖垮吞吐。

![主机内存卸载面临的 PCIe 带宽落差以及按端到端作业完成时间排序的五级显存优化启用阶梯。](fig/offload_decision_flow.svg)

掌握重计算、低精度、状态分片与异构卸载四套工具后，工程调优的判据十分明确，系统只需保证峰值显存低于物理 HBM 扣除 5 至 10 GB 碎片余量后的安全线，最终衡量方案优劣的唯一标尺是端到端作业完成时间（job completion time，简称 JCT，完成目标训练词元总量所需的实际墙钟总耗时）。越过安全线后继续叠加重计算或卸载只会侵蚀有效 MFU 并拉长 JCT，因此面对具体任务应遵循按算力与通信代价递增的五级启用次序：

1. 第一级默认启用零额外代价的现代基线，包括保留 FP32 主权重与梯度累加缓冲的 BF16 混合精度、内建注意力在线重算的 FlashAttention 融合算子，以及在 Hopper 或 Blackwell 集群验证收敛后开启的分块细粒度 FP8 矩阵乘。
2. 第二级保持目标全局批大小不变，利用梯度累积逐步调小单卡微批量 $b$，在不增加总浮点运算量的前提下线性压低激活峰值，直至微批接近损伤张量核心矩阵乘利用率的下界。
3. 第三级开启选择性激活重计算，优先丢弃高显存低算力的注意力中间态与逐元素激活，以百分之几的额外算力削去大半激活占用。
4. 第四级沿数据并行轴消除常驻冗余，优先启用零额外通信量的 ZeRO-2（`SHARD_GRAD_OP`），单卡仍放不下 $2N$ 半精度参数时再升至按 Transformer 块包裹并开启双流预取的 FSDP（`FULL_SHARD`），多机集群优先采用贴合机内 NVLink 与机间网络层级的 HSDP（`HYBRID_SHARD`）。
5. 第五级在单层激活或超大层权重依然越界、或数据并行规模过大导致 FSDP 通信无法被微批词元掩盖时引入跨轴模型并行，而将增加约三分之一前向算力的全层检查点重计算与主机 DRAM / NVMe 卸载留作物理卡数匮乏时的最后保底方案。

顺着这一阶梯走到第四与第五级的交界处，数据并行家族的物理边界便清晰显现。无论是 DDP、ZeRO-2 还是全分片的 FSDP，每张加速卡在执行算子的瞬间，依然必须在本地 HBM 中重构出完整的一层权重，并独自承载本地微批在该层产生的全部激活张量。当超大模型的单层隐藏维度继续扩张，或数万乃至数十万词元的长序列令单层激活本身逼近单卡容量极限时，训练系统就必须跨出数据并行的边界，在下一小节深入算子内部，将单个矩阵乘法的权重与激活沿隐藏维度切开，迈入张量并行。

[^814-korthikanti-2023]: Vijay Anand Korthikanti, Jared Casper, Sangkug Lym, Lawrence McAfee, Michael Andersch, Mohammad Shoeybi, and Bryan Catanzaro. Reducing Activation Recomputation in Large Transformer Models. In *Proceedings of Machine Learning and Systems (MLSys)*, 2023.
[^814-micikevicius-2018]: Paulius Micikevicius, Sharan Narang, Jonah Alben, Gregory Diamos, Erich Elsen, David Garcia, Boris Ginsburg, Michael Houston, Oleksii Kuchaiev, Ganesh Venkatesh, and Hao Wu. Mixed Precision Training. In *International Conference on Learning Representations (ICLR)*, 2018.
[^814-deepseek-2024]: DeepSeek-AI. DeepSeek-V3 Technical Report, Section 3.3 (FP8 Mixed Precision Training). Technical Report, 2024.
[^814-rajbhandari-2020]: Samyam Rajbhandari, Jeff Rasley, Olatunji Ruwase, and Yuxiong He. ZeRO: Memory Optimizations Toward Training Trillion Parameter Models. In *Proceedings of the International Conference for High Performance Computing, Networking, Storage and Analysis (SC)*, 2020.
[^814-rajbhandari-2021]: Samyam Rajbhandari, Olatunji Ruwase, Jeff Rasley, Shaden Smith, and Yuxiong He. ZeRO-Infinity: Breaking the GPU Memory Wall for Extreme Scale Deep Learning. In *Proceedings of the International Conference for High Performance Computing, Networking, Storage and Analysis (SC)*, 2021.

## 参考来源

| 来源 | 对应章节与核心内容 |
| --- | --- |
| HuggingFace *The Ultra-Scale Playbook* 与 nanotron / Picotron 文档 | Transformer 显存分项核算、激活重计算与梯度累积、FP16/BF16/FP8 混合精度训练、FP32 梯度累加钩子、ZeRO-1/2/3 通信与计算重叠数学条件及并行选型指南 |
| Rajbhandari et al., *ZeRO* (SC 2020) 与 *ZeRO-Infinity* (SC 2021)；Ren et al., *ZeRO-Offload* (USENIX ATC 2021) | 模型状态与剩余状态分类法、ZeRO-DP 三阶段显存与通信推导、ZeRO-R 三项剩余状态优化、CPU/NVMe 卸载算术强度效率模型与以带宽为中心的分片 |
| Korthikanti et al., *Reducing Activation Recomputation in Large Transformer Models* (MLSys 2023) | 标准 Transformer 单层 $34 s b h + 5 a s^2 b$ 激活字节账本与选择性激活重计算的算力显存比分析 |
| Micikevicius et al., *Mixed Precision Training* (ICLR 2018) 与 *DeepSeek-V3 Technical Report* (2024) | FP32 主权重防舍入吞没、动态损失缩放、FP32 归约累加，以及 $1 \times 128$ 激活条带配 $128 \times 128$ 权重子块的在线 FP8 量化与高精度主累加器 |
| UC Berkeley *Scalable AI* (S2026 / F2026) Lecture 4-6, 8, 12 | DDP 显存上限、FSDP 核心循环与包裹粒度、HSDP 双层拓扑映射、Hopper Transformer Engine 延迟缩放与 Blackwell MXFP8 微块缩放 |
| UCSD CSE/DSC 291 & CSE 234 *Deep Learning Systems* (2024sp-2026sp) | 显存生命周期水位曲线、重计算与主机换入换出、DeepSeek-V3 低精度常驻字节拆解及按 JCT 排序的显存优化决策流 |
| CMU 15-442/15-642 *Machine Learning Systems* (2026sp) & CMU 10-414/10-714 *Deep Learning Systems* | 反向模式自动微分的中间状态驻留代价、平方根检查点亚线性显存算法、混合精度与 ZeRO Stage 3 实现机制 |
| MIT 6.5940 *TinyML and Efficient AI Computing* (2026fa) & Stanford CS149 / CMU 15-418 (f24 / f26) | 分布式训练集合通信原语拆解、ZeRO-1/2/3 与 FSDP 逐级显存压缩比及单卡可训练模型规模上限 |
| FlagOS 开放课程（课时 28, 31, 35）与 FlagScale 最佳实践文档 | 峰值显存的常驻与激活二分法、7B 模型首步与次步 OOM 诊断、ZeRO-Offload 双原则与单卡/多卡异步流水调度 |
| 陈云霁等《智能计算系统（AICS）》第九章及实验课件；AISystem（zomi）第 2 章与第 5 章 | 张量核心各精度峰值算力对比、AMP `autocast` 与 `GradScaler` 工作流程、计算图异构子图卸载与动态内存碎片治理 |
