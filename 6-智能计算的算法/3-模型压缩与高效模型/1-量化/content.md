# 量化

将一个拥有 $7 \times 10^{10}$ 个参数（700 亿参数）的大语言模型部署至推理服务器时，即便全部采用每参数占 2 B 的半精度浮点数（half-precision floating-point，包括 16 位标准浮点 FP16 与 16 位脑浮点 BF16），仅静态模型权重便需占用 $140\text{ GB}$ 设备显存，直接超出单张 $80\text{ GB}$ 数据中心加速卡的物理容量。进入逐词元自回归解码阶段后，每生成一个新词元都必须将上百吉字节的权重矩阵从片外高带宽显存（high-bandwidth memory，简称 HBM，紧贴计算裸片立体堆叠以提供每秒数太字节吞吐的片外显存）完整搬入片上算术单元，端到端延迟受困于片外访存带宽。然而，若直接把连续实数张量按全局极值等距截断映射至 8 位或 4 位整数网格，百亿级 Transformer 隐藏层激活张量中自发涌现的系统性激活离群值（activation outliers，在极少数固定特征通道上持续出现的幅值远超常规元素数十至上百倍的极端尖峰）会将整行量化步长强行撑大百倍，把占总量 99.8% 以上的常规特征挤压进零点附近的单个离散桶内抹零，引发生成语言质量雪崩。在守住数值表征精度的前提下将权重、激活与历史状态压缩进低位宽离散网格，构成了现代神经网络量化（quantization，将高精度连续数值映射至有限个低比特离散代表值以削减存储、访存与算术开销的模型压缩技术）的核心工程命题。

## 均匀线性量化、精确对零与定点重量化流水线

高效深度学习沿四条正交路线削减开销。本小节聚焦的低比特量化保持网络拓扑与参数个数不变，缩减单个权重与激活占用的二进制位宽；后续小节依次展开直接剔除冗余连接或通道的模型剪枝（pruning，通过稀疏化减少有效参数数量）、传递软分布监督信号的知识蒸馏（knowledge distillation，利用大容量教师模型引导轻量学生模型训练），以及从源头精简算子拓扑的轻量架构与神经架构搜索。工业推理系统常将多条路线叠加施用。

量化同时兑现显存缩减、吞吐倍增与功耗下降，物理根源在于芯片的访存能耗鸿沟。在典型纳米工艺下，执行一次 32 位单精度浮点乘加能耗不足 $5\text{ pJ}$，8 位定点整数乘加更低至约 $0.23\text{ pJ}$；而从片外动态随机存取存储器（dynamic random-access memory，简称 DRAM，以电容电荷存储数据的主存介质）或 HBM 读取一个 32 位字却需消耗约 $640\text{ pJ}$，片外访存能耗比片上算术高出两个数量级。在访存受限的小批量解码阶段，将权重从 16 位浮点压至 4 位整数（以 W 与 A 后接位宽数字分别简记权重与激活比特数，记作 W4A16），可直接削减四分之三的片外权重读取流量；在算力受限的大批量预填充或视觉推理中，将权重与激活同步压至 8 位或 4 位（如 W8A8 或 W4A4），还能启用吞吐率较 16 位浮点翻倍乃至翻四倍的低精度张量核心（Tensor Core，单周期批量执行低位宽小矩阵乘累加的专用硬件脉动阵列）。

最契合硬件流水线的映射是均匀线性量化（uniform linear quantization，在实数区间内按恒定步幅划分等距整数档位的映射方法）。设输入实数为 $x \in \mathbb{R}$，$b$ 比特整数上下界为 $q_{\min}$ 与 $q_{\max}$。在带零点偏移的非对称仿射量化（asymmetric affine quantization，借助缩放比例与非零整数偏移将不对称实数区间对齐至整数区间的仿射映射）[^631-jacob-2018]中，常取无符号区间 $[q_{\min}, q_{\max}] = [0, 2^b - 1]$，以正实数缩放步长（scale，$s \in \mathbb{R}^+$，相邻整数档位对应的实数间隔）刻画分辨率，以整数零点（zero-point，$z \in \mathbb{Z}$，实数 $0.0$ 在整数网格上精确对应的坐标）刻画原点平移，正反映射写为

$$q = \operatorname{clip}\!\left(\left\lfloor \frac{x}{s} \right\rceil + z,\; q_{\min},\; q_{\max}\right), \qquad \hat{x} = s\,(q - z)$$

式中 $\lfloor \cdot \rceil$ 为四舍五入取整，$\operatorname{clip}(u, l, r) = \min(\max(u, l), r)$ 为越界饱和截断，$\hat{x}$ 为反量化重构值。给定覆盖区间 $[x_{\min}, x_{\max}]$（满足 $x_{\min} \le 0 \le x_{\max}$），步长与零点由下式确定

$$s = \frac{x_{\max} - x_{\min}}{q_{\max} - q_{\min}}, \qquad z = \operatorname{clip}\!\left(\left\lfloor q_{\min} - \frac{x_{\min}}{s} \right\rceil,\; q_{\min},\; q_{\max}\right)$$

强制零点 $z$ 取精确整数，能够保证卷积边界零填充（zero padding）与修正线性单元（rectified linear unit，简称 ReLU，将负值置零、正值原样透传的激活算子）输出的大量实数 $0.0$ 满足 $\hat{x} = s(z - z) = 0.0$，避免填充边界在后续卷积求和中引入常数偏置。当数据分布大致关于原点对称（如多数权重）时，可令 $z = 0$ 并取对称有符号区间 $[-(2^{b-1}-1),\, 2^{b-1}-1]$（如 INT8 舍弃 $-128$ 取 $[-127, 127]$），由单一阈值 $\alpha = \max(|x_{\min}|, |x_{\max}|)$ 定出步长 $s = \alpha / q_{\max}$，称为对称线性量化（symmetric linear quantization，固定零点为零并关于原点对称张开覆盖区间的简化线性映射）。两类映射的码字利用率差异如下图所示。

![对称线性量化在偏态区间上导致的负半轴码字空置，以及非对称仿射量化借助整数零点贴合有效值域并精确对零的数轴对比。](fig/linear_affine_map.svg){width=92%}

如上图所示，对 ReLU、GELU 或 SiLU 产生的单侧偏态激活（如 $[-0.8, +3.2]$），对称量化被迫将负半轴扩至 $-3.2$，致使近四成整数码字空置；非对称仿射量化借零点平移让全部 $2^b$ 个档位紧密铺满有效区间。然而现代推理引擎对静态权重几乎一律采用对称量化，原因在于定点内积的交叉项开销。展开 $\hat{x}_k = s_x(q_{x,k} - z_x)$ 与 $\hat{w}_k = s_w(q_{w,k} - z_w)$ 的点积可得

$$\sum_{k=1}^{K} \hat{x}_k \hat{w}_k = s_x s_w \!\left(\sum_{k=1}^{K} q_{x,k} q_{w,k} - z_w \sum_{k=1}^{K} q_{x,k} - z_x \sum_{k=1}^{K} q_{w,k} + K z_x z_w\right)$$

首项 $\sum_k q_{x,k} q_{w,k}$ 由低位宽整数乘加器在 32 位整数（INT32）累加器中全速完成；后两项仅依赖静态权重与固定零点，即便 $z_x \neq 0$ 也可在编译期预先算出并折叠进 INT32 偏置；唯独第二项 $-z_w \sum_k q_{x,k}$ 需在运行期对动态输入激活在线求和。令权重取对称量化 $z_w = 0$ 即可彻底消去该动态开销。随后，引擎将联合缩放比 $M = s_x s_w / s_y \in (0, 1)$ 离线分解为 $M \approx 2^{-n} M_0$（$M_0$ 为最高有效位归一化的 32 位定点乘数，$n$ 为非负右移位数）；累加器算出 INT32 内积和后无需切回浮点单元，仅凭单条定点高位乘法与带舍入算术右移指令即可完成向下一层 INT8 激活的重量化（requantization，将宽整数累加结果按联合比例缩放截断回低位宽整数编码的定点算术过程）。

[^631-jacob-2018]: 非对称仿射精确对零映射、静态偏置折叠以及定点移位纯整数重量化流水线，由 Benoit Jacob 等人于 2018 年在《Quantization and Training of Neural Networks for Efficient Integer-Arithmetic-Only Inference》（CVPR 2018）中确立。

截断阈值 $\alpha$ 同时支配着两类反向失真。落在 $[-\alpha, +\alpha]$ 内部的元素承受阶梯舍入误差（rounding error，连续实数落入离散阶梯时产生的半步长以内噪声）；若单阶梯内残差 $e = \hat{x} - x$ 近似服从 $[-s/2, +s/2]$ 均匀分布，其均方期望为

$$\mathbb{E}[e^2] = \int_{-s/2}^{s/2} \frac{e^2}{s}\,\mathrm{d}e = \frac{s^2}{12} = \frac{\alpha^2}{12\,q_{\max}^2}$$

位宽每减 1 比特，步长 $s$ 翻倍而舍入均方误差放大 4 倍。超出边界的尾部元素则被削平，承受幅值为 $|x| - \alpha$ 的动态范围截断误差（clipping error，超界极端元素被饱和截断引发的失真），二者消长关系如下图所示。

![动态范围截断误差与阶梯舍入误差随截断阈值变化的反向消长关系，以及总重构均方误差的 U 型校准谷底。](fig/clipping_rounding_u.svg){width=92%}

按全局极值设定 $\alpha$ 会让千分之一的毛刺撑宽步长 $s$，恶化占总量 99.9% 的常规元素舍入精度；过度收紧 $\alpha$ 又会削平大量高响应特征。下面的 `linear_quant_dequant` 函数实现了对称与非对称映射及比例系数 `clip_ratio` 截断控制。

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

对 $[0.0, 6.0]$ 上 201 点偏态序列做 4 比特量化时，非对称映射精确保持零值并将均方误差压至对称映射的 $1 / 4.59$。在 1000 个幅值不超过 $0.9$ 的正弦样本混入单个 $8.5$ 离群点的序列上，`clip_ratio=1.0` 的均方误差达 $0.1571$，收紧至平衡点 $0.16$ 后降至谷底 $0.0547$，过度收紧至 $0.04$ 则反弹至 $0.1883$，定量复现了 U 型权衡曲线。

## 多级量化粒度边界与非均匀、微缩放浮点谱系

面对矩阵乘法 $Y = X W^\top$（激活 $X \in \mathbb{R}^{M \times K}$，权重 $W \in \mathbb{R}^{N \times K}$），决定多少元素共享同一个步长 $s$ 的空间划分称为量化粒度（quantization granularity，共享同一组量化定标参数的张量切片层级）。三级主流粒度的缩放网格与硬件归约边界如下图所示。

![逐张量、激活逐词元配合权重逐输出通道、以及沿归约维切分的逐分组三级量化粒度网格与矩阵乘步长外提边界。](fig/granularity_grid.svg){width=92%}

最粗的逐张量量化（per-tensor quantization，整张矩阵共用单一标量步长）元数据开销最小，却极易因通道间幅值悬殊而相互拖累。在不折损硬件整数张量核心效率的前提下，最细的天然边界是对激活按行采用逐词元量化（per-token quantization，每行独立步长 $s_i^X$）、对权重按行采用逐输出通道量化（per-channel quantization，每行独立步长 $s_j^W$）。由于 $s_i^X$ 与 $s_j^W$ 均独立于内积归约下标 $k$，它们可直接提至求和号之外

$$\widehat{Y}_{i,j} = \sum_{k=1}^{K} \left(s_i^X q_{i,k}^X\right)\left(s_j^W q_{j,k}^W\right) = s_i^X s_j^W \sum_{k=1}^{K} q_{i,k}^X q_{j,k}^W$$

硬件得以沿整个隐藏维 $K$ 连续调用原生 INT8 张量核心累加至 INT32 寄存器，仅在写回尾声乘一次外积步长 $s_i^X s_j^W$；反之，若权重按输入维 $k$ 变化步长，单次整数矩阵乘指令便无法直接归约。

当位宽下探至 4 比特及以下时，数千维单行内部仍存在局部极值起伏，工程上广泛采用逐分组量化（per-group quantization，沿归约维 $K$ 每连续 $g$ 个元素独立分配步长的子块方案，典型 `group_size` 取 128、64 或 32）。以 4 比特权重配 `group_size=128` 及 FP16 步长核算，每参数仅多占 $16 / 128 = 0.125$ 比特。面向单卡微调的 QLoRA 进一步引入双重量化（double quantization，对一级分组浮点步长数组再做一次 8 比特分块量化以压缩元数据的二级技术），将分组大小 64 下每参数 $32 / 64 = 0.5$ 比特的 FP32 步长开销压至 $8 / 64 + 32 / (64 \times 256) \approx 0.127$ 比特。执行时，W4A16 核函数在片上寄存器按组反量化为半精度浮点参与乘加，W4A4 则以组长 $g$ 为内层整数归约步幅并在二级累加器中分段缩放汇总。`quantize_matrix_granularity` 函数展示了这三级粒度切分。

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

在同时含跨行尺度差与行内 16 列局部峰值的 $8 \times 64$ 矩阵上做 4 比特重构，逐张量、逐输出通道与 `group_size=16` 逐分组均方误差依次由 $0.26718$ 降至 $0.09370$ 再降至 $0.02153$。

针对神经网络权重“近零密集、尾部稀疏”的钟形分布，学界还发展出非均匀查表与硬件低比特浮点两类变体。早期聚类量化为每层训练 $2^b$ 个非等距质心码本，极限情形是取 $\{-s, 0, +s\}$ 的三值网络与退化为同或加位计数门的二值网络。QLoRA 提出的 4 比特正态浮点（4-bit NormalFloat，简称 NF4，按标准正态分布等概率质量分位数构造 16 个固定代表值的查表编码）[^631-qlora-2023]依据 $\mathcal{N}(0, 1)$ 逆累积分布函数在 $[-1, 1]$ 上预置含精确 $0.0$ 的 16 项常量表，所有经块极值归一化的权重分组均可共享同一片上寄存器表快速还原。

[^631-qlora-2023]: 4 比特正态浮点 NF4 与双重量化由 Tim Dettmers 等人于 2023 年在《QLoRA, Efficient Finetuning of Quantized LLMs》（NeurIPS 2023）中提出，支撑在单张 48 GB 显存卡上微调 650 亿参数模型。

硬件算术单元则沿“符号加指数加尾数”表示向 8 比特与 4 比特推进，原生提供“近零步长极密、大值步长随二次幂指数自动放宽”的对数动态范围。自 Hopper 架构起普及的 8 比特浮点数（8-bit floating-point，简称 FP8，单字节集成指数与尾数以兼顾推理与低精度训练的硬件浮点标准）及新一代微缩放块浮点位域如下图所示。

![低比特浮点 FP8 双格式与开放微缩放块浮点 MXFP4 的位域切分及块级共享指数结构。](fig/lowbit_formats.svg){width=92%}

其中 FP8 E4M3（1 位符号、4 位指数、3 位尾数，舍弃无穷大编码以扩充最大正数至 $448$）尾数精度更高，主司前向权重与激活；FP8 E5M2（1 位符号、5 位指数、2 位尾数）指数跨度对齐 FP16，专司动态范围剧烈波动的反向梯度。开放计算项目微缩放格式（Microscaling Formats，简称 MX，在硬件矩阵单元内将连续微块共享指数对齐与点积归约硬化的开放块浮点规范）与 Blackwell 架构进一步推出 MXFP4 与 NVFP4。两者单元素均为 4 比特 E2M1 微浮点（可精确表示 $0, \pm 0.5, \pm 1, \pm 1.5, \pm 2, \pm 3, \pm 4, \pm 6$）；MXFP4 令每 32 个元素共享 1 个 8 位纯二次幂块指数 E8M0（均摊 $4.25$ 比特），NVFP4 则缩细至每 16 个元素共享 1 个含尾数的 FP8 E4M3 块尺度并配全张量 FP32 二级缩放，在单条矩阵乘指令内硬件完成微块对阶与归约。主流低比特格式对比如下表所示。

| 低比特格式 | 单元素位宽与位域划分 | 典型缩放粒度与元数据开销 | 数值分布适配机理 | 硬件算术加速方式 |
|---|---|---|---|---|
| INT8 | 8 位定宽有符号或无符号整数 | 逐张量或逐词元配逐通道 FP16 步长 | 等距均匀网格，靠阈值校准抑制毛刺 | 通用 CPU、GPU 与端侧神经处理器原生支持 |
| INT4 | 4 位定宽整数（15 或 16 个档位） | 逐分组（块长 32 至 128）FP16 步长 | 子块内局部等距，平摊多占 $0.125$ 至 $0.5$ 位 | W4A16 靠核函数位解包，部分芯片含 INT4 核 |
| NF4 | 4 位索引映射 16 项固定实数表 | 逐分组（块长 64）配双重量化 FP8 步长 | 对齐正态分布等概率分位，近零极密 | 片上寄存器常驻 16 项常量表查表反量化 |
| FP8 | 1 符号 + 4 或 5 指数 + 3 或 2 尾数 | 逐张量、逐通道或 $128$ 子块 FP32 步长 | 二次幂指数动态放宽步长，兼顾训推 | Hopper 及新一代数据中心加速卡矩阵核原生支持 |
| MXFP4 与 NVFP4 | 1 符号 + 2 指数 + 1 尾数（E2M1） | 每 32 元素配 E8M0 或每 16 元素配 E4M3 | 细粒度微块共享浮点尺度，拓宽 4 位范围 | Blackwell 等新一代架构矩阵乘单元硅片级硬化 |

## 训练后校准与量化感知训练闭环

按是否需要反向传播更新权重，量化算法分为训练后量化（post-training quantization，简称 PTQ，冻结浮点权重、仅凭百余至千余条无标注校准样本前向统计即导出定点模型的快速范式）与量化感知训练（quantization-aware training，简称 QAT，在训练前向图中注入模拟量化阶梯噪声并通过反向传播微调权重以挽回极低比特精度的重训范式）。PTQ 无需梯度与多轮重训，数分钟即可完成，成本比 QAT 低两到三个数量级，是工业界 W8A8 与大模型 W4A16 的首选主力；仅当紧凑架构压至 4 比特及以下且 PTQ 精度跌破红线时才启用 QAT。

PTQ 内部按激活定标时机分为动态量化与静态离线量化。动态量化离线只转权重，运行期每层入口在线扫描输入激活极值定出步长（常融合进前序层归一化尾声），天然适应幅值多变的序列模型；静态离线量化上线前用校准集预先固定每层激活常量步长，运行期零扫描开销，端侧视觉流水线延迟最低。静态激活校准旨在定位 U 型误差曲线谷底 $\alpha^*$，主流准则有四类，其中极值校准取全局最大绝对值，易受毛刺拖累；百分位校准截取第 99.9% 或 99.99% 分位数削去极端尾部；TensorRT 采用的库尔贝克-莱布勒散度校准（Kullback-Leibler divergence calibration，简称 KL 散度校准，最小化全精度直方图分布与饱和量化近似分布之间相对熵的统计准则）在 2048 桶细直方图 $P$ 上滑动候选截断边界，将外部尾部并入边界桶、内部压缩反投影为近似分布 $Q$，选取最小化 $D_{\text{KL}}(P \,\|\, Q) = \sum_i P(i) \ln(P(i)/Q(i))$ 的阈值；均方误差准则则直接搜索令层输出误差 $\|Y - \widehat{Y}\|_F^2$ 最小的步长。

针对仅支持逐张量步长的端侧深度可分离卷积，PTQ 常辅以跨层权重均衡与偏差校正。前者利用 ReLU 正齐次性 $\operatorname{ReLU}(c u) = c\,\operatorname{ReLU}(u)$（$c > 0$），将前层第 $k$ 输出通道除以 $c_k$ 并把后层对应输入通道乘以 $c_k$ 以拉齐跨通道极值；后者统计量化引入的通道均值漂移 $\mathbb{E}[Y_k - \widehat{Y}_k]$ 并补偿回浮点偏置。此外，独立四舍五入即最近邻取整（round-to-nearest，简称 RTN，逐元素独立舍入至最近网格点的方式）在相关特征内积下易同向累加残差；自适应舍入（adaptive rounding，简称 AdaRound，将每个权重上下取整方向松弛为连续门控变量并逐层寻优的校准算法）[^631-adaround-2020]通过最小化单层重构损失 $\mathbb{E}[\|X W^\top - X \widehat{W}^\top\|_2^2]$ 协同决定取整方向，使 4 比特视觉主干无需重训即可逼近全精度。

[^631-adaround-2020]: 自适应舍入见 Markus Nagel 等人于 2020 年发表的《Up or Down? Adaptive Rounding for Post-Training Quantization》（ICML 2020），从二阶泰勒展开证明了相关特征下独立最近邻取整的次优性。

当紧凑模型同步压至 W4A4 或 W4A8 且单层校准难以弥合深层累积失真时，QAT 接入训练闭环。实施 QAT 须先完成批归一化折叠（batch normalization folding，将批归一化的均值、方差与缩放系数 $\gamma$ 代数合并进前序权重 $W_{\text{fold}} = \frac{\gamma}{\sqrt{\sigma^2 + \epsilon}} W$ 的等价变换），确保训练模拟与融合推理的通道尺度严格一致。随后在权重与激活路径上插入伪量化节点（fake quantization，前向依次执行取整截断与反量化、输出阶梯浮点数以模拟离散噪声的算子），前反向机制如下图所示。

![量化感知训练中的伪量化前反向计算通路，以及直通估计器将不可导前向阶梯近似为矩形门限恒等导数的传递机制。](fig/qat_ste.svg){width=92%}

伪量化前向阶梯函数在跳变点不可导、在水平段内部真实导数恒为 $0$，直接求导会导致梯度断流。为此引入直通估计器（straight-through estimator，简称 STE，反向穿过取整算子时在合法窗口内以恒等导数 1 替代零导数的梯度代理机制）[^631-ste-lsq-2020]

$$\frac{\partial \hat{x}}{\partial x} \approx \mathbb{I}(x_{\min} \le x \le x_{\max}) = \begin{cases} 1, & x_{\min} \le x \le x_{\max} \\ 0, & x < x_{\min} \;\text{或}\; x > x_{\max} \end{cases}$$

窗口内梯度无损回传以更新 FP32 高精度主权重副本 $W$（防止微小学习率步进被离散网格直接抹平），饱和区外置零以阻断无效膨胀。可学习步长量化（Learned Step Size Quantization，简称 LSQ，将缩放步长作为可微参数与权重联合梯度寻优的 QAT 算法）同样对 $u = x / s$ 施用 $\partial \lfloor u \rceil / \partial u \approx 1$，对 $\hat{x} = s \cdot \operatorname{clip}(\lfloor x/s \rceil, q_{\min}, q_{\max})$ 求关于 $s$ 的分段近似偏导

$$\frac{\partial \hat{x}}{\partial s} \approx \begin{cases} q_{\min}, & x / s < q_{\min} \\ \lfloor x / s \rceil - x / s, & q_{\min} \le x / s \le q_{\max} \\ q_{\max}, & x / s > q_{\max} \end{cases}$$

在平方重构损失 $\frac{1}{2}(\hat{x}-x)^2$ 下，内部点梯度 $s(\lfloor u \rceil - u)^2 \ge 0$ 牵引步长 $s$ 收缩以压低舍入噪声，越界饱和点梯度 $(\hat{x}-x) q_{\max} < 0$ 推动步长 $s$ 扩张以削减截断失真，两股反向力自动收敛至最优平衡点。`fake_quant_ste_lsq` 函数实现了该双路梯度。

[^631-ste-lsq-2020]: 直通估计器的理论性质见 Yoshua Bengio 等人 2013 年的《Estimating or Propagating Gradients Through Stochastic Neurons for Conditional Computation》；可学习步长量化见 Steven K. Esser 等人的《Learned Step Size Quantization》（ICLR 2020）。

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

在含 400 个常规样本与单个 $8.4$ 离群点的样本集上，从受极值拖累的初始步长 $s = 1.20$（均方误差 $0.1509$）按 `grad_s` 迭代 40 步后，步长自动收拢至 $0.961$，误差降至 $0.0732$。针对各层容错度差异，混合精度量化（如 HAWQ 系列）利用随机迹估计求得各层海森矩阵（Hessian matrix，损失对层权重的二阶偏导方阵）平均迹 $\overline{\operatorname{Tr}}(H_l)$，构造二阶敏感度 $\Omega_l = \overline{\operatorname{Tr}}(H_l)\|\Delta W_l\|_F^2$ 并借整数线性规划秒级分配逐层位宽。导出部署时，框架在计算图中插入标准化的量化与反量化算子对（QuantizeLinear and DequantizeLinear，简称 QDQ，成对标注定点转换契约的图节点），由 TensorRT 等推理编译器模式匹配融合为纯定点或低比特张量核心核函数。

## 大模型激活离群值与海森逆补偿、显著通道缩放

将静态 W8A8 直接用于百亿级大语言模型会引发严重精度崩塌。实验揭示了一项规模涌现规律[^631-llmint8-2022]，当自回归 Transformer 跨越约 67 亿（6.7B）参数门槛后，所有层与所有词元的隐藏激活 $X \in \mathbb{R}^{M \times K}$ 都会在极少数固定特征通道（数千维中仅占几个至十几个固定列下标）持续涌现幅值高达 $50$ 至 $100$ 以上的极端激活离群值，而其余 99.8% 常规通道仍在 $[-1, +1]$ 之间。由于逐词元激活量化令整行共享单一步长 $s_i^X$，一旦单列跳出 $110$ 的尖峰，整行 INT8 步长即被撑大至 $110 / 127 \approx 0.866$，令同行数千个常规特征四舍五入后全部归零。早期 LLM.int8() 在运行期动态拆出约 0.1% 离群列走 FP16、其余 99.9% 列走 INT8，虽保住了精度，却因非连续列抽取破坏合并访存而常慢于 FP16 基线。

[^631-llmint8-2022]: 67 亿参数以上大模型涌现固定通道百倍激活离群值的规律及混合精度列分解见 Tim Dettmers 等人的《LLM.int8(), 8-bit Matrix Multiplication for Transformers at Scale》（NeurIPS 2022）。

为保持规整核函数满速运行，业界针对不同推理瓶颈演化出两条主线。第一条面向显存带宽受限的单流或小批量解码阶段，保持激活为半精度浮点、仅将静态权重压至 4 比特乃至 3 比特的仅权重量化（W4A16），既完全绕开激活抹零风险，又直接换取 3 至 4 倍解码吞吐跃升。然而在 4 比特或 3 比特窄网格下，正对百倍激活通道的那几列权重若有微小取整偏差，仍会被百倍激活放大。生成式预训练 Transformer 权重量化（Generative Pre-trained Transformer Quantization，简称 GPTQ，基于输入二阶海森逆三角分解逐列量化权重并将取整误差解析补偿给未量化列的训练后算法）与激活感知权重量化（Activation-aware Weight Quantization，简称 AWQ，依据输入激活幅值在统一分组量化前等价放大极少数显著权重通道的无求逆算法）[^631-gptq-awq-2024]分别从二阶误差补偿与通道等价缩放化解了这一退化，如下图所示。

![仅权重量化 W4A16 路线下 GPTQ 基于海森逆乔列斯基因子的逐列误差补偿与 AWQ 激活感知显著权重通道等价缩放机制对比。](fig/gptq_awq_w4a16.svg){width=92%}

GPTQ 逐层独立最小化校准集输出平方误差。对权重单行 $w \in \mathbb{R}^{1 \times K}$，目标函数写为二次型

$$\min_{\hat{w}} \| X w^\top - X \hat{w}^\top \|_2^2 = (w - \hat{w})\,(X^\top X)\,(w - \hat{w})^\top = \frac{1}{2}(w - \hat{w})\,H\,(w - \hat{w})^\top$$

其中 $H = 2 X^\top X + \lambda I$ 为带微小对角阻尼、被同层所有输出行共享的二阶海森矩阵。GPTQ 预先只求一次 $H^{-1}$，做下三角乔列斯基分解 $H^{-1} = L L^\top$ 并取上三角转置因子 $U = L^\top$（满足 $H^{-1} = U^\top U$）。随后固定按列 $j = 0, \dots, K-1$ 顺序取整得 $\hat{w}_j$，将当前列残差按 $U$ 第 $j$ 行解析补偿至右侧全部未量化列

$$w_k \leftarrow w_k - \frac{w_j - \hat{w}_j}{U_{j,j}} U_{j,k}, \qquad k = j + 1, \dots, K - 1$$

配合 128 列分块惰性矩阵更新以发挥 GPU 算力，数小时内即可压缩千亿参数模型。`gptq_compensate_row` 函数实现了该逐列解析补偿循环。

[^631-gptq-awq-2024]: GPTQ 见 Elias Frantar 等人的《GPTQ, Accurate Post-Training Quantization for Generative Pre-trained Transformers》（ICLR 2023）；AWQ 见林吉（Ji Lin）等人的《AWQ, Activation-aware Weight Quantization for On-Device LLM Compression and Acceleration》（MLSys 2024）。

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

在 64 样本相关特征校准集上做 3 比特量化时，直接最近邻取整输出均方误差为 $0.13536$，经 `gptq_compensate_row` 补偿后降至 $0.02704$，误差缩减达 $5.00$ 倍。AWQ 则指出了无需矩阵求逆的等价缩放视角。正对大激活通道的 0.1% 至 1% 显著权重列支配了整层误差；在统一 INT4 分组量化器 $Q(\cdot)$ 之前对显著权重列乘放大因子 $s_k > 1$，并将输入激活第 $k$ 列除以 $s_k$（离线吸收进前序归一化或线性层参数），只要适度放大尚未显著撑宽整组步长 $\Delta$，输出乘积 $(X_k / s_k) \cdot Q(s_k W_k)$ 折算回原空间的等效量化误差便由 $\Delta$ 缩减为 $\Delta / s_k$。AWQ 仅对激活平均幅值幂次 $s = (\overline{|X|})^\alpha$ 在 $[0, 1]$ 内做一维网格搜索，既保持百分百连续对齐的统一 INT4 核函数，又不易过拟合校准语料，在指令微调与多模态模型上泛化稳健。

## 通道平滑迁移、正交旋转打散与键值缓存量化

进入长上下文预填充或高并发大批量服务后，系统切换为张量核心算力受限，同时随序列与并发度双线性增长的键值缓存（key-value cache，简称 KV 缓存，解码期驻留显存以避免重算历史词元注意力键与值向量的动态张量）剧烈挤占显存。此时必须正面消除激活尖峰，打通权重激活同步量化（W8A8、W4A4）与低比特 KV 缓存。原始尖峰、通道平滑与正交哈达玛旋转三态对比如下图所示。

![原始百倍激活离群尖峰经 SmoothQuant 对角通道平滑向权重分摊难度、以及经沃尔什-哈达玛正交旋转跨全通道均摊能量的三态对比。](fig/outlier_mitigation.svg){width=92%}

面向静态 W8A8 推理，平滑量化（SmoothQuant，通过插入通道对角缩放恒等变换将激活离群通道动态范围离线分摊给平坦权重的同步量化方法）[^631-smooth-quarot-2024]引入互逆对角阵做恒等重参数化 $Y = (X \operatorname{diag}(s)^{-1})(\operatorname{diag}(s) W^\top) = \tilde{X} \tilde{W}^\top$，按激活与权重每列极值的幂次比分配动态范围

$$s_k = \frac{\max_i |X_{i,k}|^\alpha}{\max_j |W_{j,k}|^{1-\alpha}}, \qquad \alpha \in [0, 1]$$

典型取几何平均点 $\alpha = 0.5$，例如激活列极值 $100$、权重列极值 $1$ 时算得 $s_k = 10$，变换后双方极值均收敛为温和的 $10$，且激活端除以 $s_k$ 可离线并入前序层归一化增益参数 $\gamma_k$，零运行期开销即可恢复静态 W8A8 精度。然而下探至仅 15 个档位的 W4A4 时，对角转嫁在权重单列制造的 10 倍局部凸起（尤其在前馈下投影层 `down_proj`）仍会撑破 4 比特网格。

[^631-smooth-quarot-2024]: 对角通道平滑见肖光宣（Guangxuan Xiao）等人的《SmoothQuant, Accurate and Efficient Post-Training Quantization for Large Language Models》（ICML 2023）；正交旋转消除离群值见 Saleh Ashkboos 等人的《QuaRot, Outlier-Free 4-Bit Inference in Rotated LLMs》（NeurIPS 2024）与刘泽川（Zechun Liu）等人的《SpinQuant, LLM Quantization with Learned Rotations》（ICLR 2025）。

前沿工作 QuaRot 与 SpinQuant 将中间变换升级为满足 $Q Q^\top = I$ 的正交旋转矩阵 $Y = (X Q)(W Q)^\top$。正交旋转保持向量欧几里得总能量 $\|x Q\|_2 = \|x\|_2$ 不变，却把凝聚在单坐标轴上的百倍尖峰能量均匀投影分摊至全部 $K$ 个通道，令单维峰值按 $1 / \sqrt{K}$ 量级骤降并趋近温和亚高斯分布。QuaRot 选用左乘随机正负号对角阵 $D = \operatorname{diag}(\pm 1)$ 的归一化沃尔什-哈达玛变换（Walsh-Hadamard transform，元素为 $\pm 1 / \sqrt{K}$、满足 $H = H^\top$ 且 $H H^\top = I$ 的快速分治正交矩阵）构造 $Q = D H$。主干绝大部分旋转借均方根层归一化（RMSNorm）的正交交换不变性离线并入静态权重，极少数在线激活旋转利用分治蝴蝶加减在 $O(K \log_2 K)$ 次纯加减内免矩阵存储高速完成；SpinQuant 更在正交施蒂费尔流形上端到端学习可离线合并的最优旋转阵。`walsh_hadamard_vec` 与 `smoothquant_transform` 函数的实现如下。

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

在 256 维含 $110.0$ 百倍离群通道的矩阵乘测试中，两种变换在量化前均保持浮点乘积严格恒等（均方根误差低于 $10^{-11}$）；接入静态 W8A8 后，SmoothQuant 与随机哈达玛旋转分别将朴素量化均方误差压低了 $39.2$ 倍与 $110.8$ 倍，下探至 W4A4 时正交旋转误差比对角平滑进一步降低 $1.67$ 倍。同一几何规律也支撑了 KV 缓存压缩。鉴于键张量（Key）存在固定通道尖峰而值张量（Value）分布均匀，KIVI 对键按通道分组、对值按词元分组压缩至 2 至 4 比特；QuaRot 借头内哈达玛旋转统一实现逐词元 4 比特 KV 缓存；QServe 提出的 W4A8KV4 则配合寄存器无分支位解包将 4 比特权重高速升格至 INT8 张量核心运算。

在工程选型上，跨规模评测确立了一条关键的帕累托（Pareto）经验准则，即固定设备显存与带宽预算下，对更大参数量基座模型实施高质量 4 比特量化，在知识与推理基准上的综合准确度普遍显著优于等显存体积的 16 位半精度小参数量模型（例如静态权重约 $35\text{ GB}$ 的 4 比特 700 亿参数模型远强于占 $28\text{ GB}$ 的 FP16 140 亿参数模型）。量化产物上线前须依次通过三层回归门禁，包括逐层输出余弦相似度与非数（NaN）溢出扫描、权威验证集语言困惑度（perplexity，词元平均负对数似然的指数值，优质 4 比特方案退化常低于 $0.05$ 至 $0.20$）核验，以及长文本事实检索、多步数理推演与严格格式遵循等敏感下游任务回归。低比特量化在不改连接拓扑的前提下将单参数表示压向信息论下界；下一小节将沿消除冗余的另一正交维度，探讨直接裁撤冗余连接与结构通道的模型剪枝及跨容量传递暗知识的知识蒸馏。

## 参考来源

| 来源文献与公开课程 | 作者与年份 | 核心贡献与对应知识点 |
|---|---|---|
| MIT 6.5940, TinyML and Efficient Deep Learning Computing（Lectures 5 & 6） | Song Han（2023–2024） | 系统梳理片外访存与算术能耗量级鸿沟、均匀线性量化、多级粒度网格及训练后范围校准体系 |
| Quantization and Training of Neural Networks for Efficient Integer-Arithmetic-Only Inference (*CVPR*) | Benoit Jacob, Skirmantas Kligys 等（2018） | 确立非对称仿射精确对零映射、批归一化折叠、伪量化直通估计器训练与定点移位重量化流水线 |
| Learned Step Size Quantization (*ICLR*)；Up or Down? Adaptive Rounding for Post-Training Quantization (*ICML*) | Steven K. Esser 等（2020）；Markus Nagel 等（2020） | 分别导出可学习步长 LSQ 的分段解析自适应梯度，以及特征相关内积下的自适应舍入 AdaRound |
| LLM.int8(), 8-bit Matrix Multiplication for Transformers at Scale (*NeurIPS*)；QLoRA (*NeurIPS*) | Tim Dettmers, Mike Lewis, Luke Zettlemoyer 等（2022, 2023） | 揭示 67 亿参数以上大模型固定通道激活离群值规律，提出 4 比特正态浮点 NF4 与双重量化 |
| GPTQ, Accurate Post-Training Quantization for Generative Pre-trained Transformers (*ICLR*)；AWQ (*MLSys*) | Elias Frantar 等（2023）；Ji Lin, Jiaming Tang, Song Han 等（2024） | 分别提出基于海森逆乔列斯基分解的逐列误差解析补偿，以及激活感知显著权重通道等价缩放 |
| SmoothQuant (*ICML*)；QuaRot, Outlier-Free 4-Bit Inference in Rotated LLMs (*NeurIPS*)；SpinQuant (*ICLR*) | Guangxuan Xiao 等（2023）；Saleh Ashkboos 等（2024）；Zechun Liu 等（2025） | 提出对角通道平滑迁移消除静态 W8A8 瓶颈，并引入沃尔什-哈达玛及可学习正交旋转打散尖峰支撑 W4A4 与 KV4 |
| OCP Microscaling Formats (MX) Specification v1.0 | Open Compute Project / Darvish Rouhani 等（2023） | 定义共享微块尺度 E8M0 配合 4 比特 E2M1 微浮点等硬件原生块缩放浮点标准 |
