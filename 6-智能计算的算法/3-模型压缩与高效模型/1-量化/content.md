# 量化

在 6.1 与 6.2 中我们看到，深度神经网络与大语言模型的表达水平随参数规模扩张而持续跃升，前沿基座模型参数量已普遍跨越百亿乃至数千亿量级。然而，将庞大的浮点模型部署至云端服务器或边缘终端时，系统会立即撞上显存容量、片外访存带宽与运行功耗三道物理高墙。与此同时，训练收敛的模型参数存在显著统计冗余，大量权重密集分布在零值附近且对微小扰动并不敏感。消除冗余表示以削减存储与计算开销，构成了 6.3“模型压缩与高效模型”全节的核心议题。本小节承接 2.1.2 介绍的整数与浮点数机器表示，系统阐述神经网络量化（quantization）从线性映射原理到百亿级大模型离群值抑制算法的完整体系。

沿用全书约定，下文提及“主机”时均指负责模型加载与离线校准的 CPU 主机，提及“加速器”时指图形处理器（GPU）或神经网络处理器（NPU），并以 `W` 与 `A` 后接位宽数字（如 `W8A8`、`W4A16`）简记权重（weight）与激活（activation）的量化比特数。本小节按“数学映射、粒度变体、校准微调、离群抑制”四步推进，整体逻辑如下图所示。

![本小节的逻辑结构导图。从百亿级模型参数冗余与片外显存带宽瓶颈出发，依次剖析均匀线性量化与误差权衡、多级量化粒度与低比特变体、训练后校准与量化感知训练，以及大语言模型激活离群值抑制前沿算法。](fig/roadmap.svg){width=94%}

第一部分将概述模型压缩的四条技术路线与访存能耗机理，推导对称线性量化与带零点偏移的非对称仿射量化公式，定量剖析截断误差与舍入误差的权衡规律，并说明定点整数乘累加与重量化流程。

第二部分将讨论缩放因子在多维张量上的共享粒度与编码扩展，从矩阵乘内积结构划清逐张量、逐词元配合逐通道以及逐分组量化的硬件兼容性边界，并介绍聚类码本、4 比特正态浮点 `NF4` 以及硬件原生 `FP8` 与微缩放块浮点 `MXFP4`、`NVFP4` 格式。

第三部分与第四部分将探讨量化参数求解与极低位宽精度恢复，依次剖析无需重训的训练后量化校准准则与自适应舍入，以及接入反向传播的伪量化节点、直通估计器、可学习步长、混合精度搜索与推理图融合部署。

第五部分与第六部分将攻克百亿级大语言模型固定通道百倍激活离群值引发的量化崩塌难题，在访存受限解码场景下拆解仅权重量化 `W4A16` 代表算法 GPTQ 与 AWQ，在算力受限与长序列场景下剖析 SmoothQuant 通道平滑、正交哈达玛旋转打散（QuaRot / SpinQuant）以及键值缓存量化与校验准则。

读完本小节，读者应当能够推演对称与非对称线性量化公式，说明零点精确对零的意义及截断与舍入误差权衡；能够从内积求和解释不同量化粒度的硬件边界，区分 `NF4`、`FP8` 与微缩放块浮点；能够对比训练后量化与量化感知训练，写出直通估计器与可学习步长的近似梯度；能够阐明激活离群值令朴素 `W8A8` 崩塌的原因，对比 GPTQ、AWQ、SmoothQuant 与正交旋转的代数机制与适用场景（正文末尾附有简明参考解答，供学完对照自检）。

## 模型压缩概述与均匀线性量化

现代高效深度学习沿着四条正交路线削减开销。第一条是本小节聚焦的低比特量化，它保持网络拓扑与参数总数不变，通过缩减权重与激活占用的二进制位宽（如从 `FP32` 或 `FP16` / `BF16` 压至 `INT8` 或 `INT4`）压缩体积并加速算术。第二条是 6.3.2 介绍的模型剪枝（pruning），直接剔除冗余连接或特征通道以减少参数个数。第三条同样在 6.3.2 展开的知识蒸馏（knowledge distillation），利用大容量教师模型指导轻量学生模型训练。第四条是 6.3.3 与 6.3.4 探讨的轻量高效架构设计与神经架构搜索。工业部署常将多条路线叠加使用。

量化兑现真实加速与节能的根源在于芯片的“存储墙”与访存能耗鸿沟。在典型工艺下，一次 32 位浮点乘加能耗不足 5 皮焦耳，8 位整数乘加仅约 0.2 皮焦耳，而从片外动态随机存取存储器（DRAM）或高带宽显存（HBM）读取 32 位数据却需消耗数百皮焦耳，访存能耗高出运算两个数量级。尤其在小批量推理与大模型自回归解码阶段，延迟完全受困于片外权重搬运带宽。将权重从 `FP16` 压至 `INT4` 可令访存字节数骤减四分之三；若权重与激活同步压至 `INT8`、`FP8` 或 `INT4`，还能启用吞吐率翻倍乃至翻四倍的低比特张量核心（Tensor Core）。

最契合硬件流水线的映射是均匀线性量化（uniform linear quantization）。设实数输入为 $x \in \mathbb{R}$，$b$ 比特整数上下界为 $q_{\min}$ 与 $q_{\max}$。在带零点偏移的非对称仿射量化（asymmetric affine quantization）中，常取 $[q_{\min}, q_{\max}] = [0, 2^b - 1]$，以实数缩放步长（scale）$s \in \mathbb{R}^+$ 表示相邻整数档位的实数间隔，以整数零点（zero-point）$z$ 表示实数 $0$ 对应的整数坐标，正反映射公式为

$$q = \text{clip}\!\left(\left\lfloor \frac{x}{s} \right\rceil + z,\; q_{\min},\; q_{\max}\right), \qquad \hat{x} = s\,(q - z)$$

其中 $\lfloor \cdot \rceil$ 为四舍五入取整，$\text{clip}(u, l, r) = \min(\max(u, l), r)$ 为饱和截断，$\hat{x}$ 为重构值。给定覆盖区间 $[x_{\min}, x_{\max}]$（令 $x_{\min} \le 0 \le x_{\max}$），步长与零点由下式确定

$$s = \frac{x_{\max} - x_{\min}}{q_{\max} - q_{\min}}, \qquad z = \text{clip}\!\left(\left\lfloor q_{\min} - \frac{x_{\min}}{s} \right\rceil,\; q_{\min},\; q_{\max}\right)$$

强制零点 $z$ 取精确整数，能够保证卷积边界零填充（zero padding）与修正线性单元（ReLU）产生的大量实数 $0.0$ 满足 $\hat{x} = s(z - z) = 0$，避免填充区域在后续累加中引入常数偏置。若数据分布大致关于原点对称（如多数权重），可固定 $z = 0$ 并取对称有符号区间 $[-(2^{b-1}-1), 2^{b-1}-1]$（如 `INT8` 取 $[-127, 127]$），由单一阈值 $\alpha = \max(|x_{\min}|, |x_{\max}|)$ 定出步长 $s = \alpha / q_{\max}$，即对称线性量化（symmetric linear quantization）。两种映射差异及截断阈值引发的双重误差权衡如下图所示。

![对称线性量化与非对称仿射量化的数轴映射对比及动态范围截断误差与阶梯舍入误差的权衡规律。左栏展示单侧偏态激活下非对称仿射映射通过零点偏移避免负半轴码字空置；右栏展示截断阈值过小引发尾部饱和截断、阈值过大拉宽步长恶化阶梯舍入的 U 型总误差曲线。](fig/linear_quant.svg){width=94%}

如上图左栏所示，对 ReLU、GELU 或 SiLU 产生的单侧偏态激活，对称量化被迫把覆盖区间对称拉宽，导致负半轴大量整数码字空置；非对称仿射量化借助零点 $z$ 让全部 $2^b$ 个档位紧密铺满有效区间。然而工业界对权重张量几乎一律采用对称量化，原因在于整数内积的交叉项开销。展开 $\hat{x}_k = s_x(q_{x,k} - z_x)$ 与 $\hat{w}_k = s_w(q_{w,k} - z_w)$ 的点积可得

$$\sum_{k=1}^{K} \hat{x}_k \hat{w}_k = s_x s_w \!\left(\sum_{k=1}^{K} q_{x,k} q_{w,k} - z_w \sum_{k=1}^{K} q_{x,k} - z_x \sum_{k=1}^{K} q_{w,k} + K z_x z_w\right)$$

首项 $\sum_k q_{x,k} q_{w,k}$ 由硬件整数乘加单元在 32 位整数（`INT32`）累加器中高速完成；后两项仅依赖静态权重与常数，即使 $z_x \neq 0$ 也可在编译期预先算好并入偏置；唯独第二项 $-z_w \sum_k q_{x,k}$ 需在运行期对动态输入激活在线求和。令权重采用对称量化（$z_w = 0$）即可彻底消去该动态开销！随后，硬件将联合缩放比 $M = s_x s_w / s_y$（该比值在实测网络中恒落在区间 $(0, 1)$ 内）离线分解为 $M \approx 2^{-n} M_0$ 的规范形式，其中 $M_0$ 为最高有效位归一化的 32 位定点整数乘数，$n$ 为非负右移位数；累加器算出 `INT32` 内积和后，无需切回高功耗的浮点除法器，仅靠单条定点高位乘法与带舍入的算术右移指令即可在整数流水线内一步完成向下一层 `INT8` 激活的重量化（requantization）。

均匀线性量化同时受制于两类反向误差（见前图右栏）。落在 $[- \alpha, \alpha]$ 内部的元素承受阶梯舍入误差（rounding error），若单阶梯内误差近似服从 $[-s/2, s/2]$ 均匀分布，其均方期望为 $\int_{-s/2}^{s/2} (e^2 / s)\,\mathrm{d}e = s^2 / 12$，位宽每减 1 比特，步长翻倍而均方误差膨胀 4 倍；超出边界的尾部元素则承受 $|x| - \alpha$ 的动态范围截断误差（clipping error）。盲目按全局极值放大 $\alpha$ 会撑宽步长 $s$ 恶化占总量 99.9% 的常规元素舍入精度，过度收紧 $\alpha$ 又会引发严重尾部饱和失真。下面给出纯 Python 标准库编写的教学示意函数 `linear_quant_dequant`（完整代码与测试见配套仓库 `code/quant_sim.py` 与 `code/test.py`）。

```python
def linear_quant_dequant(xs, bits=8, symmetric=True, clip_ratio=1.0):
    """执行均匀对称线性量化或带零点非对称仿射量化并返回重构序列、步长与零点。"""
    if symmetric:
        qmin, qmax = -(1 << (bits - 1)) + 1, (1 << (bits - 1)) - 1
        amax = max(abs(v) for v in xs) * clip_ratio
        s = amax / qmax if amax > 0.0 else 1.0
        z = 0
    else:
        qmin, qmax = 0, (1 << bits) - 1
        xmin = min(0.0, min(xs) * clip_ratio)
        xmax = max(0.0, max(xs) * clip_ratio)
        s = (xmax - xmin) / (qmax - qmin) if xmax > xmin else 1.0
        z = max(qmin, min(qmax, half_up_round(qmin - xmin / s)))
    qs = [max(qmin, min(qmax, half_up_round(v / s) + z)) for v in xs]
    x_hat = [s * (q - z) for q in qs]
    return x_hat, s, z
```

在 `code/test.py` 中，对 $[0.0, 6.0]$ 上的偏态激活做 4 比特量化时，非对称映射精确保持零值并将均方误差压缩至对称映射的 1/4.59；在掺入单个 `8.5` 离群点的千点序列上，将 `clip_ratio` 从 `1.0` 收紧至 `0.16` 使总均方误差由 `0.1571` 降至谷底 `0.0547`，过度收紧至 `0.04` 则反弹至 `0.1883`，直观复现了 U 型权衡规律。

## 量化粒度与非线性、低比特浮点变体

面对矩阵乘法 $Y = X W^\top$（激活 $X \in \mathbb{R}^{M \times K}$，权重 $W \in \mathbb{R}^{N \times K}$），决定多少元素共享同一个步长 $s$ 称为量化粒度（quantization granularity）。三种主流粒度的网格划分与矩阵乘兼容性边界如下图所示。

![逐张量、激活逐词元配合权重逐输出通道、以及沿归约维切分的逐分组三种量化粒度的缩放因子网格与硬件矩阵乘兼容性对比。步长能否跨越内积归约下标外提，是区分单次整数张量核心累加与分段缩放累加的核心边界。](fig/granularity_grid.svg){width=94%}

最粗的逐张量量化（per-tensor）令整张矩阵共用单一标量步长，元数据开销最小，但不同通道幅值悬殊时极易被大通道拖累。在不折损硬件整数张量核心效率的前提下，最细的天然边界是对激活按行采用逐词元量化（per-token，每行步长 $s_i^X$）、对权重按行采用逐输出通道量化（per-channel，每行步长 $s_j^W$）。由于 $s_i^X$ 与 $s_j^W$ 均独立于归约下标 $k$，它们可直接外提至内积求和号之外

$$\widehat{Y}_{i,j} = s_i^X s_j^W \sum_{k=1}^{K} q_{i,k}^X q_{j,k}^W$$

硬件得以沿整个隐藏维 $K$ 连续调用原生 `INT8` 张量核心累加至 `INT32` 寄存器，仅在写回显存尾声乘一次外积步长 $s_i^X s_j^W$。反之，若让权重按输入通道变化步长 $s_k^W$，单次整数矩阵乘指令便无法直接归约。

当位宽下探至 4 比特及以下时，长达数千的单行通道仍存在局部峰值干扰，因此广泛采用子字节逐分组量化（per-group，典型组长 `group_size = 128` 或 `32`），沿归约维 $K$ 每 $g$ 个连续元素分配一个 `FP16` 步长。以 `group_size = 128` 为例，平摊元数据开销仅 $16 / 128 = 0.125$ 比特；若结合双重量化（double quantization）将分组步长本身再量化为 `FP8`，开销更可压至约 `0.06` 比特。执行时，`W4A16` 核函数在片上寄存器按组反量化为浮点参与乘加，`W4A4` 则以组长 $g$ 为内层整数归约块并在二级累加器中分段缩放求和。配套函数 `quantize_matrix_granularity` 演示了这三级粒度切分，如下所示。

```python
def quantize_matrix_granularity(mat, bits=4, group_size=0):
    """按逐张量（0）、逐输出通道（-1）或逐分组（>0）粒度执行对称量化重构。"""
    rows, cols = len(mat), len(mat[0])
    if group_size == 0:
        flat = [v for row in mat for v in row]
        rec, _, _ = linear_quant_dequant(flat, bits=bits, symmetric=True)
        return [rec[r * cols : (r + 1) * cols] for r in range(rows)]
    step = cols if group_size < 0 else group_size
    out = []
    for row in mat:
        rec_row = []
        for c0 in range(0, cols, step):
            seg, _, _ = linear_quant_dequant(row[c0 : c0 + step], bits=bits, symmetric=True)
            rec_row.extend(seg)
        out.append(rec_row)
    return out
```

针对神经网络权重“近零密集、尾部稀疏”的钟形分布特征，学界与业界还发展出非均匀码本与低比特浮点两类变体。早期 $K$ 均值聚类码本量化为每层聚类出 $2^b$ 个非等距浮点质心，权重仅存 $b$ 比特索引并在推理时查表；推至极限则是仅取 $\{-s, 0, +s\}$ 的三值网络与将乘加退化为同或（XNOR）加位计数逻辑门的二值网络（BNN）。面向大模型微调的 QLoRA 提出了信息论分位数最优的 4 比特正态浮点（4-bit NormalFloat，简称 `NF4`）[^qlora-nf4]，它依据标准正态分布 $\mathcal{N}(0, 1)$ 的逆累积分布函数在 $[-1, 1]$ 上划分出 16 个等概率质量代表值（含精确 `0.0`），所有经块内极值归一化的权重分组均可共享同一张 16 项寄存器常量表快速查表还原。

[^qlora-nf4]: `NF4` 与双重量化由 Tim Dettmers 等人于 2023 年在《QLoRA, Efficient Finetuning of Quantized LLMs》（NeurIPS 2023）中提出，支撑在单张 48 GB 加速卡上高效微调 650 亿参数模型。

芯片架构则沿着 2.1.2 介绍的“符号 + 指数 + 尾数”科学计数表示向 8 比特与 4 比特持续推进，使算术单元原生具备“近零处步长极密、大值处步长随二次幂指数自动放宽”的对数动态范围。现代主流 AI 加速器（自 NVIDIA Hopper 架构起）原生支持互补的 `FP8` 双格式，其中 `E4M3`（1 位符号、4 位指数、3 位尾数，不设无穷大编码以扩充最大可表实数至 `448`）相对尾数精度更高，主司前向传播的权重与激活张量；`E5M2`（1 位符号、5 位指数、2 位尾数）指数跨度与 `FP16` 完全一致，覆盖十余个数量级的动态范围，专门承载数值跨度剧烈的反向传播梯度张量。新一代架构（如 Blackwell 及开放计算项目 OCP 微缩放规范 Microscaling Formats，简称 MX）更将“块分组共享缩放”直接硬化进了矩阵单元硅片，推出块缩放微浮点 `MXFP4` 与 `NVFP4`。两者内部每个元素均采用 4 比特 `E2M1` 极简浮点（可精确表示 $0, \pm 0.5, \pm 1, \pm 1.5, \pm 2, \pm 3, \pm 4, \pm 6$），其中 `MXFP4` 令每 `32` 个连续元素共享 1 个 8 比特纯二次幂块指数 `E8M0`，`NVFP4` 则将分组进一步缩细至每 `16` 个元素共享 1 个含尾数精度的 `FP8 E4M3` 块缩放因子并配合全张量 `FP32` 二级缩放，在单条矩阵乘累加指令内同步完成微块指数对齐与点积归约。主流编码特征对比如下表所示。

| 量化格式 | 单元素位宽与结构 | 典型缩放粒度与元数据 | 分布适配特性 | 硬件原生加速支持 |
|---|---|---|---|---|
| `INT8` | 8 位定宽整数 | 逐张量或逐词元配逐通道 `FP16` 步长 | 等距网格，需校准抑制极端尾部 | 各类 CPU、GPU 与端侧 NPU 普遍原生支持 |
| `INT4` | 4 位定宽整数 | 逐分组（`32` 至 `128`）`FP16` 步长 | 子块等距，元数据平摊 `0.125` 至 `0.5` 位 | `W4A16` 靠核函数位解包，部分芯片含 `INT4` 核 |
| `NF4` | 4 位索引查 16 项固定表 | 逐分组（`64`）配双重量化 `FP8` 步长 | 贴合正态权重等概率分位，近零极密 | 靠片上寄存器常量表快速查表反量化 |
| `FP8` | 1 符号 + `4/5` 指数 + `3/2` 尾数 | 逐张量、逐通道或 `128` 块 `FP32` 步长 | 指数动态范围，兼顾推理与低精度训练 | Hopper 及新一代 GPU 与云端 AI 芯片原生支持 |
| `MXFP4` / `NVFP4` | 1 符号 + 2 指数 + 1 尾数（`E2M1`） | 每 `32` 配 `E8M0` 或每 `16` 配 `E4M3` 尺度 | 硬件微块浮点，大幅拓宽 4 比特动态范围 | 新一代数据中心 GPU（如 Blackwell）矩阵核硬化 |

## 训练后量化与激活范围校准

按是否需要反向传播重训，量化算法分为训练后量化（post-training quantization，简称 PTQ）与量化感知训练（quantization-aware training，简称 QAT）。PTQ 仅用百余至千余条无标注校准样本跑几轮前向推理即可在数分钟至数十分钟内导出模型，成本比需在完整语料上微调的 QAT 低数个数量级。工业实践普遍优先采用 PTQ，在 `W8A8` 与大模型 `W4A16` 上已成绝对主力；仅在轻量紧凑网络压至 4 比特及以下且 PTQ 精度跌破红线时才启用 QAT。

PTQ 内部按激活步长定标时机分为动态量化与静态离线量化。动态量化离线只量化静态权重，运行期每层在线扫描当前输入激活极值定出步长（常融合进前序归一化核函数尾声），天然适配输入多变的序列模型；静态离线量化则在部署前利用校准集锁死每层激活常量步长，运行期零扫描开销，在端侧视觉流水线上延迟最低。

静态量化的核心是激活范围校准，即定位 `fig/linear_quant.svg` 右栏的总误差谷底 $\alpha^\star$，主流准则有四类。第一类极值校准（MinMax）取全局最大绝对值，易受异常毛刺拖累；第二类百分位校准（Percentile）截取第 `99.9%` 或 `99.99%` 分位数削去极端毛刺；第三类库尔贝克-莱布勒散度校准（Kullback-Leibler divergence，简称 KL 散度校准，TensorRT 经典熵校准器）将激活统计为 2048 桶细直方图 $P$，滑动候选截断边界将外部尾部并入边界桶、内部压缩反投影为 128 桶量化分布 $Q$，选取最小化相对熵 $D_{\text{KL}}(P \,\|\, Q) = \sum_i P(i) \ln(P(i)/Q(i))$ 的阈值；第四类均方误差校准（MSE）直接搜索令张量或层输出重构误差 $\|Y - \widehat{Y}\|_F^2$ 最小的步长。

针对缺乏逐通道支持的端侧深度可分离卷积，PTQ 常辅以跨层权重均衡与偏差校正。跨层权重均衡利用 ReLU 正齐次性 $\text{ReLU}(s u) = s\,\text{ReLU}(u)$（$s > 0$），将前层第 $c$ 输出通道除以 $s_c$ 并把后层对应输入通道乘以 $s_c$ 以拉平跨通道幅值差；偏差校正则统计量化引入的通道均值漂移 $\mathbb{E}[Y_c - \widehat{Y}_c]$ 并加回浮点偏置予以抵消。此外，独立四舍五入（最近邻取整，简称 RTN）在相关输入特征下容易同向累加舍入误差，自适应舍入（AdaRound）[^adaround-ref]将每个权重的上下取整方向松弛为连续门控变量，逐层最小化校准集输出重构损失 $\mathbb{E}[\|X W^\top - X \widehat{W}^\top\|_2^2]$，使 4 比特视觉主干网络在数分钟局部寻优后即可逼近全精度。

[^adaround-ref]: 自适应舍入见 Markus Nagel 等人的《Up or Down? Adaptive Rounding for Post-Training Quantization》（ICML 2020），从二阶泰勒展开证明了独立最近邻取整在相关特征内积下的次优性。

## 量化感知训练、混合精度与推理部署

当轻量紧凑网络压至 `W4A4`、`W4A8` 等极低位宽且离线校准难以弥合多层累积失真时，量化感知训练（QAT）将离散化噪声显式引入训练前向图，驱动权重微调至对量化网格鲁棒的平坦损失盆地。实施 QAT 须先完成批归一化折叠（batch normalization folding），即将批归一化（BN）的均值 $\mu$、方差 $\sigma^2$ 与缩放 $\gamma$ 代数合并进前序权重 $W_{\text{fold}} = \frac{\gamma}{\sqrt{\sigma^2 + \epsilon}} W$ 后再送入伪量化，确保训练模拟与融合推理的通道步长严格一致。

QAT 在权重与激活路径上插入伪量化节点（fake quantization），前向先离散取整再乘回步长输出阶梯浮点数 $\hat{x} = s \cdot \text{clip}(\lfloor x/s \rceil + z, q_{\min}, q_{\max})$。反向传播面临的核心障碍是阶梯函数在跳变点不可导、在水平台阶内部导数恒等于 $0$，直接求导会导致梯度瞬间归零断流。为此引入直通估计器（straight-through estimator，简称 STE）[^ste-lsq-ref]，在反向传播时将取整算子局部导数近似为 $1$，同时保留越界饱和区的零导数截断

$$\frac{\partial \hat{x}}{\partial x} \approx \mathbb{I}(x_{\min} \le x \le x_{\max}) = \begin{cases} 1, & x_{\min} \le x \le x_{\max} \\ 0, & x < x_{\min} \;\text{或}\; x > x_{\max} \end{cases}$$

合法区间内的元素无损回传上游梯度以更新 `FP32` 高精度主权重副本 $W$（防止微小学习率更新被离散网格直接抹平），饱和区外部则归零阻断无效膨胀。伪量化通路与直通估计器导数窗口如下图所示。

![量化感知训练中的伪量化前反向通路与直通估计器导数传递机制。左栏展示高精度主权重经伪量化注入离散噪声并由反向梯度更新主副本与可学习步长；右栏对比前向阶梯曲线与反向矩形导数门限窗口。](fig/qat_ste.svg){width=94%}

可学习步长量化（Learned Step Size Quantization，简称 LSQ）同样施用 $\partial \lfloor u \rceil / \partial u \approx 1$，将步长 $s$ 纳入梯度下降联合优化。对对称伪量化 $\hat{x} = s \cdot \text{clip}(\lfloor x/s \rceil, q_{\min}, q_{\max})$ 求关于 $s$ 的近似偏导，令 $u = x/s$，在未饱和区内由乘法求导得 $\lfloor u \rceil + s \cdot (-x/s^2) = \lfloor u \rceil - u$，合写为

$$\frac{\partial \hat{x}}{\partial s} \approx \begin{cases} q_{\min}, & x / s < q_{\min} \\ \lfloor x / s \rceil - x / s, & q_{\min} \le x / s \le q_{\max} \\ q_{\max}, & x / s > q_{\max} \end{cases}$$

以重构损失 $\frac{1}{2}(\hat{x}-x)^2$ 审视，内部点满足 $(\hat{x}-x)(\lfloor u \rceil - u) = s(\lfloor u \rceil - u)^2 \ge 0$，始终拉动步长 $s$ 收缩以压低舍入噪声；外部饱和点（如 $u > q_{\max}$）满足 $(\hat{x}-x)q_{\max} < 0$，始终推动步长 $s$ 扩张以消除截断损失，两股反向力在训练中自动收敛至最优平衡点。配套函数 `fake_quant_ste_lsq` 实现了该双路梯度，如下所示。

[^ste-lsq-ref]: 直通估计器的系统分析见 Yoshua Bengio 等人的《Estimating or Propagating Gradients Through Stochastic Neurons for Conditional Computation》（2013 年）；可学习步长量化见 Steven K. Esser 等人的《Learned Step Size Quantization》（ICLR 2020）。

```python
def fake_quant_ste_lsq(x, s, qmin, qmax, grad_out):
    """伪量化节点的前向取整重构，以及反向直通估计器（STE）对输入与步长的近似梯度。"""
    u = x / s
    if u < qmin:
        x_hat, grad_x, grad_s = s * qmin, 0.0, grad_out * qmin
    elif u > qmax:
        x_hat, grad_x, grad_s = s * qmax, 0.0, grad_out * qmax
    else:
        u_bar = half_up_round(u)
        x_hat = s * u_bar
        grad_x = grad_out
        grad_s = grad_out * (u_bar - u)
    return x_hat, grad_x, grad_s
```

由于网络首尾层与瓶颈注意力投影对扰动极敏感，而宽阔中间层容错性强，混合精度量化（如海森感知 HAWQ 系列）利用随机迹估计求得各层海森平均迹 $\overline{\text{Tr}}(H_l)$，结合候选位宽扰动范数构造二阶敏感度 $\Omega_l = \overline{\text{Tr}}(H_l)\|\Delta W_l\|_2^2$，配合硬件算子实测延迟表通过整数线性规划秒级求出显存或延迟约束下总敏感度最低的逐层位宽分配。最终导出时，训练框架以显式“量化与反量化算子对”（QuantizeLinear / DequantizeLinear，简称 QDQ）标注计算图精度契约；TensorRT、ONNX Runtime 等推理图编译器通过模式匹配将相邻 `DQ`、矩阵乘卷积与后继 `Q` 节点整体融合为纯定点或低比特张量核心核函数。

## 大语言模型激活离群值与仅权重量化

当研究者将成熟的静态 `W8A8` 直接用于百亿级大语言模型时，却遭遇了严重的精度崩塌。实验揭示了一项规模涌现规律[^llmint8-ref]，当自回归 Transformer 模型跨过约 67 亿（6.7B）参数门槛后，所有层与所有词元的隐藏激活中，会自发在极少数固定特征通道（仅占数千维中的几个至十几个固定列下标）持续涌现幅值高达 `50` 至 `100` 以上的极端激活离群值（activation outliers），而其余 `99.8%` 常规通道幅值仍在 `[-1, 1]` 之间。

[^llmint8-ref]: 67 亿参数以上大模型涌现固定通道激活离群值的规律及混合精度列分解见 Tim Dettmers 等人的《LLM.int8(), 8-bit Matrix Multiplication for Transformers at Scale》（NeurIPS 2022）。

无论是逐张量还是逐词元激活量化，同一词元的全部 $K$ 个通道都共享单一步长 $s_i^X$。一旦单个固定通道跳出 `100` 的尖峰，整行 `INT8` 步长便被撑大至 $100 / 127 \approx 0.79$，令其余幅值约 `0.3` 的数千个正常特征通道四舍五入后全部归零，困惑度随即崩塌。早期 `LLM.int8()` 在运行期动态切出幅值超 `6.0` 的 `0.1%` 离群列走 `FP16` 矩阵乘、其余 `99.9%` 列走 `INT8` 再求和；虽保住了精度，但运行期按列抽取不连续子矩阵破坏了合并访存，端到端延迟反而常慢于 `FP16` 基线。

为保持规整核函数高速执行，业界针对推理的不同瓶颈阶段发展出两条主线。第一条面向单流或小批量自回归解码阶段，此时每步仅生成单个词元，延迟百分百卡在从高带宽显存读取权重的访存带宽上。采用保持激活为半精度浮点、仅将权重压至 4 比特的仅权重量化（`W4A16`），即可避开激活抹零风险并直接换取 3 至 4 倍解码吞吐提升。

在 `W4A16` 乃至 3 比特下，大激活通道仍会放大对应权重列的微小舍入误差。GPTQ 算法[^gptq-awq-ref]通过逐层最小化校准集层输出重构误差化解了这一退化。对权重单行 $w \in \mathbb{R}^{1 \times K}$，目标函数为二次型

$$\min_{\hat{w}} \| X w^\top - X \hat{w}^\top \|_2^2 = (w - \hat{w})\,(X^\top X)\,(w - \hat{w})^\top = \frac{1}{2}(w - \hat{w})\,H\,(w - \hat{w})^\top$$

其中 $H = 2 X^\top X + \lambda I$ 为带微小对角阻尼的共享二阶海森矩阵。GPTQ 先一次性对海森逆矩阵做下三角乔列斯基（Cholesky）分解 $H^{-1} = L L^\top$ 并取上三角转置阵 $U = L^\top$（满足 $H^{-1} = U^\top U$），随后按列 $j = 0, \dots, K-1$ 依次取整得到 $\hat{w}_j$，利用舒尔补等价关系将当前列误差解析补偿至右侧所有未量化列 $w_k \leftarrow w_k - \frac{w_j - \hat{w}_j}{U_{j,j}} U_{j,k}$（$k > j$），并按 128 列分块惰性更新以跑满 GPU 矩阵算力，数十分钟即可压缩千亿参数模型。配套函数 `gptq_compensate_row` 展示了该机制，如下所示。

[^gptq-awq-ref]: GPTQ 见 Elias Frantar 等人的《GPTQ, Accurate Post-Training Quantization for Generative Pre-trained Transformers》（ICLR 2023）；AWQ 见林吉（Ji Lin）等人的《AWQ, Activation-aware Weight Quantization for On-Device LLM Compression and Acceleration》（MLSys 2024）。

```python
def gptq_compensate_row(w_row, h_inv_upper, bits=4):
    """基于海森逆矩阵的上三角乔列斯基因子逐列量化权重，并将量化误差解析补偿至未量化列。"""
    k_dim = len(w_row)
    qmax = (1 << (bits - 1)) - 1
    amax = max(abs(v) for v in w_row)
    s = amax / qmax if amax > 0.0 else 1.0
    w_work = list(w_row)
    w_quant = [0.0] * k_dim
    for j in range(k_dim):
        q_j = max(-qmax, min(qmax, half_up_round(w_work[j] / s)))
        w_hat_j = s * q_j
        w_quant[j] = w_hat_j
        err = (w_work[j] - w_hat_j) / h_inv_upper[j][j]
        for col in range(j + 1, k_dim):
            w_work[col] -= err * h_inv_upper[j][col]
    return w_quant
```

在 `code/test.py` 的相关特征测试中，3 比特量化经 `gptq_compensate_row` 补偿后输出均方误差仅为 `0.02704`，较直接最近邻取整（RTN，误差 `0.13536`）降低了整整 5 倍。另一代表算法激活感知权重量化（Activation-aware Weight Quantization，简称 AWQ）则给出了不易过拟合校准语料分布的等价缩放视角。AWQ 观察到权重各输入通道的重要性极不均衡，正对大激活离群通道的那 `0.1%` 至 `1%` 显著权重列（salient weight channels）一旦产生舍入偏差，会被百倍激活放大并主导整层输出误差。AWQ 摒弃了破坏访存连续性的混合精度列拆分，转而在统一 `INT4` 分组量化前对显著权重列乘上适度的放大因子 $s_k > 1$（同时将输入激活第 $k$ 列除以 $s_k$，并将该逆缩放离线吸收进前序归一化或线性投影参数中）。只要适度放大尚未显著撑宽整组的极值步长 $\Delta$，放大并取整后的权重配合缩小后的激活 $x_k / s_k$ 相乘，折算到层输出上的等效反量化误差便由原本的 $\Delta$ 显著缩减为 $\Delta / s_k$！AWQ 仅对激活通道平均幅值的幂次 $s = (\overline{|X|})^\alpha$ 在 `[0, 1]` 区间内做极简一维网格搜索即可定出最优指数 $\alpha$，全程无需反向传播或矩阵求逆，既保持了百分百规整的统一 `INT4` 核函数，又在指令微调与多模态视觉语言模型上展现出极强的跨领域泛化鲁棒性。

## 权重激活同步量化与正交旋转打散

进入长上下文预填充（prefill）或高并发大批量服务阶段后，系统切换为算力受限，同时随序列膨胀的键值缓存（KV cache，见 6.2.3）剧烈挤占显存。此时必须正面消除激活尖峰，实现权重激活同步量化（`W8A8`、`W4A4`）与低比特键值缓存以调用低比特张量核心。原始尖峰、SmoothQuant 通道平滑与正交哈达玛旋转打散三态对比如下图所示。

![大语言模型激活离群值经 SmoothQuant 等价通道缩放迁移与沃尔什-哈达玛正交旋转打散前后的三态特征幅值对比。两种变换均严格保持浮点矩阵乘积代数恒等，分别通过跨张量迁移量化难度或跨通道均摊尖峰能量消除量化瓶颈。](fig/outlier_mitigation.svg){width=94%}

面向静态 `W8A8` 推理，SmoothQuant[^smooth-rot-ref]利用激活固定通道尖峰与权重平坦分布的不对称性，引入对角平滑向量 $s$ 做恒等变换 $Y = (X\,\text{diag}(s)^{-1})(\text{diag}(s)\,W^\top) = \tilde{X}\tilde{W}^\top$，按激活与权重每列极值的幂次比分配动态范围

$$s_k = \frac{\max_i |X_{i,k}|^\alpha}{\max_j |W_{j,k}|^{1-\alpha}}$$

典型取几何平均点 $\alpha = 0.5$，例如激活极值 `100`、权重极值 `1` 时算得 $s_k = 10$，变换后双方极值均收敛为温和的 `10`，且激活端除以 $s_k$ 可直接离线吸收进前序层归一化缩放参数 $\gamma_k$ 中，零运行期开销即可恢复静态 `W8A8` 精度。然而下探至仅有 15 个对称档位的 `W4A4` 时，对角缩放转嫁到权重上的 10 倍局部突起（尤其在前馈下投影层 `down_proj`）仍会令权重与激活双双失真。

[^smooth-rot-ref]: SmoothQuant 见肖光宣（Guangxuan Xiao）等人的《SmoothQuant, Accurate and Efficient Post-Training Quantization for Large Language Models》（ICML 2023）；正交旋转消除离群值见 Saleh Ashkboos 等人的《QuaRot, Outlier-Free 4-Bit Inference in Rotated LLMs》（NeurIPS 2024）与刘泽川（Zechun Liu）等人的《SpinQuant, LLM Quantization with Learned Rotations》（ICLR 2025）。

前沿工作 QuaRot 与 SpinQuant 将恒等变换升级为满足 $Q Q^\top = I$ 的正交旋转矩阵 $Y = (X Q)(W Q)^\top$。正交旋转保持向量欧几里得总能量 $\|x Q\|_2 = \|x\|_2$ 不变，却把集中在单坐标轴上的百倍尖峰能量均匀投影分摊到全部 $K$ 个通道上，使单维峰值按 $1/\sqrt{K}$ 量级骤降并趋近易量化的高斯分布！QuaRot 选用带随机正负号对角阵 $D = \text{diag}(\pm 1)$ 的归一化沃尔什-哈达玛变换 $Q = D H$（元素为 $\pm 1/\sqrt{K}$），主干大部分旋转依托均方根归一化（RMSNorm）的正交不变性离线并入静态权重，少量在线激活旋转利用分治蝴蝶加减在 $O(K \log_2 K)$ 时间内免矩阵存储高速完成；SpinQuant 更在正交施蒂费尔流形上端到端学习可离线合并的最优旋转阵。配套函数 `walsh_hadamard_vec` 与 `smoothquant_transform` 如下所示。

```python
def walsh_hadamard_vec(vec):
    """对二次幂长度向量执行正交归一化沃尔什-哈达玛变换，满足 H = H^T 且 H H^T = I。"""
    h = list(vec)
    n = len(h)
    span = 1
    while span < n:
        for i in range(0, n, span * 2):
            for j in range(i, i + span):
                u, v = h[j], h[j + span]
                h[j], h[j + span] = u + v, u - v
        span *= 2
    inv_norm = 1.0 / math.sqrt(n)
    return [v * inv_norm for v in h]


def smoothquant_transform(X, W, alpha=0.5):
    """按激活与权重逐特征通道极值的幂次比计算平滑因子，构造代数等价的平滑激活与权重。"""
    cols = len(X[0])
    scales = []
    for k in range(cols):
        act_max = max(abs(row[k]) for row in X)
        w_max = max(abs(row[k]) for row in W)
        scales.append((act_max ** alpha) / (w_max ** (1.0 - alpha)))
    x_smooth = [[row[k] / scales[k] for k in range(cols)] for row in X]
    w_smooth = [[row[k] * scales[k] for k in range(cols)] for row in W]
    return x_smooth, w_smooth, scales
```

在 `code/test.py` 的 256 维百倍离群通道矩阵乘测试中，两种变换在量化前均保持浮点乘积严格恒等；进入静态 `W8A8` 后，SmoothQuant 与随机哈达玛旋转分别将朴素量化均方误差压低了 `39.2` 倍与 `110.8` 倍，且在 `W4A4` 下正交旋转优势更加突出。同理，键值缓存中键张量（Key）存在固定通道尖峰而值张量（Value）相对均匀，KIVI 等方案遂对键按通道、对值按词元分组量化，QuaRot 则借在线头内哈达玛旋转统一实现 4 比特键值缓存；QServe 提出的 `W4A8KV4` 进一步配合寄存器无分支位解包将 4 比特数据先升格至 `INT8` 张量核心消费（底层子字节位解包融合核函数详见 7.4.4，量化键值缓存服务调度详见 8.2.2）。

在模型选型与工程交付上，大量跨参数规模的缩放定律评测确立了一条至关重要的帕累托（Pareto）经验准则，即在固定的总显存容量与带宽预算下，对更大参数量基座模型实施 4 比特量化在几乎所有推理与知识基准上的综合准确度，都显著优于运行等显存体积的 16 比特半精度小参数量模型（例如占用约 35 GB 显存的 4 比特 700 亿参数模型远强于占用约 28 GB 显存的 `FP16` 140 亿参数模型）。量化产物推向生产环境前还必须执行三层严格回归校验，第一层是逐层余弦相似度与非数（`NaN`）溢出的数值健康扫描，第二层是在权威验证语料上测量语言困惑度（perplexity）的微小增量（优质 4 比特量化困惑度回退常控制在 `0.05` 至 `0.2` 以内），第三层则是在长文本大海捞针、数学代码多步推理与严格格式遵循等对尾部量化噪声高度敏感的下游任务集上执行端到端核验。紧接着的 6.3.2 将探讨直接削减参数连接数的模型剪枝与跨模型传递暗知识的知识蒸馏。

## 本节核心问题参考解答

关于线性量化映射、精确对零与误差权衡，非对称仿射量化以步长 $s = (x_{\max}-x_{\min})/(q_{\max}-q_{\min})$ 与整数零点 $z = \text{clip}(\lfloor q_{\min}-x_{\min}/s \rceil, q_{\min}, q_{\max})$ 执行 $q = \text{clip}(\lfloor x/s \rceil + z, q_{\min}, q_{\max})$ 及反量化 $\hat{x} = s(q-z)$。零点取整使实数 $0.0$ 无损对齐以消除零填充偏置，并避免偏态激活浪费负半轴码字；权重取对称 $z_w = 0$ 则旨在消去内积中依赖动态激活在线求和的交叉项 $-z_w \sum_k q_{x,k}$。阈值过小招致尾部截断失真，过大则拉宽步长恶化 $s^2/12$ 阶梯舍入噪声。

关于量化粒度硬件边界与低比特变体，内积 $\sum_{k=1}^K X_{i,k} W_{j,k}$ 中激活逐词元步长 $s_i^X$ 与权重逐输出通道步长 $s_j^W$ 均与归约下标 $k$ 无关，可外提至求和号外完整复用整数张量核心；逐分组量化（如 `group_size = 128`）沿归约维切块兜底 4 比特精度，需在寄存器按组反量化或分段缩放累加。`NF4` 用正态等概率分位数固定 16 项查表码字；`FP8` 以 `E4M3` 保前向精度、以 `E5M2` 保反向梯度动态范围；`MXFP4` 与 `NVFP4` 在硬件矩阵核内硬化了微块共享尺度的 `E2M1` 浮点归约。

关于 PTQ 与 QAT 边界及直通估计器梯度，PTQ 仅靠百余条无标注样本通过极值、KL 散度或重构误差离线定标（辅以 AdaRound），主导 `W8A8` 与大模型 `W4A16`；QAT 面向极低位宽敏感模型，先折叠批归一化再插入伪量化节点，反向用直通估计器 $\partial \hat{x}/\partial x \approx \mathbb{I}(x_{\min} \le x \le x_{\max})$ 回传梯度更新高精度主权重，可学习步长 LSQ 以区间内 $\lfloor x/s \rceil - x/s$、饱和区 $q_{\min}/q_{\max}$ 的近似梯度自动平衡内部舍入与外部截断。

关于大模型激活离群值抑制算法，67 亿参数以上模型在少数固定通道涌现百倍激活尖峰，撑大整行步长令其余正常通道在朴素 `W8A8` 下归零。访存受限解码的 `W4A16` 路线中，GPTQ 用海森逆乔列斯基因子逐列将权重量化误差解析补偿至后续列，AWQ 通过等价放大保护正对大激活的 `1%` 显著权重通道；算力受限同步量化路线中，SmoothQuant 按通道极值幂次比把激活难度离线迁移给权重以恢复 `W8A8`，QuaRot 与 SpinQuant 则利用正交旋转 $(X Q)(W Q)^\top$（如 $O(K \log K)$ 随机哈达玛变换）将单通道尖峰均匀打散至全通道，支撑 `W4A4` 与 4 比特键值缓存。

## 参考来源

- 韩松（Song Han），麻省理工学院 6.5940《TinyML and Efficient Deep Learning Computing》公开课程讲义（第 5、6 讲），访存能耗、线性量化、粒度网格与训练后校准体系
- Benoit Jacob 等，Quantization and Training of Neural Networks for Efficient Integer-Arithmetic-Only Inference（CVPR，2018 年），非对称仿射精确对零、批归一化折叠、伪量化直通估计器与定点重量化
- Steven K. Esser 等，Learned Step Size Quantization（ICLR，2020 年），以及 Markus Nagel 等，Up or Down? Adaptive Rounding for Post-Training Quantization（ICML，2020 年），可学习步长解析梯度与自适应舍入
- Elias Frantar 等，GPTQ（ICLR，2023 年），以及林吉（Ji Lin）等，AWQ（MLSys，2024 年），大模型仅权重量化的海森逆逐列误差补偿与激活感知显著通道缩放
- Tim Dettmers 等，LLM.int8()（NeurIPS，2022 年）与 QLoRA（NeurIPS，2023 年），肖光宣（Guangxuan Xiao）等，SmoothQuant（ICML，2023 年），以及 Saleh Ashkboos 等，QuaRot（NeurIPS，2024 年），激活离群值、`NF4`、通道平滑迁移与正交哈达玛旋转打散
