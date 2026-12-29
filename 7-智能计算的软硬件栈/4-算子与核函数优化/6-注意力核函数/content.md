# 注意力核函数

在大语言模型与多模态 Transformer 架构中，单个注意力头接收查询矩阵（query）$Q \in \mathbb{R}^{N_q \times d}$、键矩阵（key）$K \in \mathbb{R}^{N_{kv} \times d}$ 与值矩阵（value）$V \in \mathbb{R}^{N_{kv} \times d}$，其中 $N_q$ 为查询序列长度，$N_{kv}$ 为键值序列长度，$d$ 为单头特征维度（常见取值为 64 或 128）。在模型训练与提示词预填充（prefill）阶段，查询与键值覆盖同一段输入上下文，满足 $N_q = N_{kv} = N$。缩放点积注意力（scaled dot-product attention，通过特征维度平方根缩放内积并按行执行指数概率加权的序列关联算子）依次经由三步变换生成输出矩阵 $O \in \mathbb{R}^{N \times d}$：

$$S = \frac{Q K^\top}{\sqrt{d}} \in \mathbb{R}^{N \times N}, \qquad P = \text{Softmax}(S) \in \mathbb{R}^{N \times N}, \qquad O = P V \in \mathbb{R}^{N \times d}$$

式中 $\text{Softmax}(S)$ 对分数矩阵 $S$ 的每一行独立执行指数归一化，第 $i$ 行第 $j$ 列权重为 $P_{ij} = \exp(S_{ij}) / \sum_{k=1}^{N} \exp(S_{ik})$。在自回归语言模型中，求指数前还需施加因果掩码（causal mask，将所有满足 $j > i$ 的未来词元位置分数置为 $-\infty$ 以阻断未来信息泄露的掩码规则），使未来位置的注意力权重精确归零。

将上述三步变换放到现代加速器的分层存储体系（见 7.4.1）上核算物理开销，立即就能看清朴素实现的性能悬崖。服务器级图形处理器的半精度浮点（FP16 或脑浮点 BF16，每元素占 2 字节）张量核心峰值算力可达每秒数百万亿至上千万亿次浮点运算，而片外高带宽显存（high-bandwidth memory，简称 HBM，容量达数十吉字节但带宽受引脚与功耗限制的片外主显存）的读写带宽通常仅有每秒数太字节，两者之间隔着带宽高达每秒数十太字节但单核容量仅百余千字节的片上静态随机存取存储器（static random-access memory，简称 SRAM，构成图形处理器共享内存的高速片上存储介质）。朴素三步实现分三次独立启动核函数，第一步读取 $Q, K$ 算出完整的 $N \times N$ 分数矩阵 $S$ 并写回片外 HBM，第二步从 HBM 读回整张 $S$ 执行掩码与行归一化后再把 $N \times N$ 概率矩阵 $P$ 写回 HBM，第三步再从 HBM 读回 $P$ 与 $V$ 相乘写出 $O$。

以长文档理解与代码仓库推理常见的序列长度 $N = 32768$、单头维度 $d = 128$、半精度每元素 2 字节核算这笔存储账本，输入与输出张量 $Q, K, V, O$ 各自仅含 $N d = 4194304$ 个元素，单个张量占用 8 MiB；单头中间矩阵 $S$ 或 $P$ 却包含 $N^2 = 1073741824$ 个元素，仅一个注意力头的一张中间矩阵就要占用整整 2 GiB 片外显存，多头并发或保存前向概率矩阵 $P$ 供反向传播求导时会迅速耗尽显存容量。即便序列缩短至显存足以容纳的范围，朴素三步流程在 HBM 上累计读写的标量元素总数也高达 $4 N^2 + 4 N d$，当 $N \gg d$ 时完全受控于二次方项 $4 N^2$。由于第二步逐元素归一化算术强度不足 1 FLOP/Byte，加速卡绝大部分时间都停留在等待片外显存总线搬运 $S$ 与 $P$ 上，张量核心长期处于闲置等待状态。

## 在线 Softmax 递推与 FlashAttention 片上分块

在 7.4.2 的通用矩阵连乘 $(Q K^\top) V$ 中，线性加乘法满足结合律，输出可以直接拆解为各键值列块局部乘积的累加；插入行级 Softmax 之后，传统矩阵分块便无法直接跨越这层全局行耦合。第 $i$ 行第 $j$ 列的数值稳定归一化权重写为

$$P_{ij} = \frac{e^{S_{ij} - m_i}}{\sum_{k=1}^{N} e^{S_{ik} - m_i}}, \qquad m_i = \max_{1 \le k \le N} S_{ik}$$

该式同时依赖整行全部 $N$ 个分数的全局最大值 $m_i$（用于平移指数自变量以防止指数上溢，见 7.2.2 与 7.4.4）以及整行平移指数的全局分母和 $\ell_i = \sum_{k=1}^{N} e^{S_{ik} - m_i}$。在扫完最后一个键分块之前，核函数无法提前获知真实的 $m_i$ 与 $\ell_i$。

解开全局行耦合的代数工具是在线归一化指数（online softmax，在单遍流式扫描中借指数差值因子动态修正历史归一化分母的递推算法）[^746-milakov-2018]，FlashAttention 则进一步将该重缩放规则推广至输出矩阵 $O$ 的分块乘累加器上[^746-dao-fa1-2022]。固定任意单个查询行（暂略去行下标 $i$），设核函数从左至右按列分块宽度 $B_c$ 扫描键矩阵与值矩阵，在前序历史区间 $\text{old}$ 扫描完毕时，寄存器中维护了历史最大分数 $m_{\text{old}}$、相对于 $m_{\text{old}}$ 的历史平移指数和 $\ell_{\text{old}} = \sum_{k \in \text{old}} e^{s_k - m_{\text{old}}}$，以及尚未除以分母的未归一化部分输出行向量 $O_{\text{old}} = \sum_{k \in \text{old}} e^{s_k - m_{\text{old}}} V_k \in \mathbb{R}^{1 \times d}$。当新一块尺寸为 $B_c \times d$ 的键值分块 $(K_{\text{tile}}, V_{\text{tile}})$ 读入片上 SRAM 并算出 $B_c$ 个局部注意力分数 $s_{\text{tile}} = (s_1, \dots, s_{B_c})$ 后，核函数在不重读任何历史键值块的约束下按三步更新状态三元组。

第一步更新合并区间的局部行最大值，先求当前块内最大值 $m_{\text{tile}} = \max_{1 \le c \le B_c} s_c$，再与历史最大值取较大者：

$$m_{\text{new}} = \max(m_{\text{old}}, m_{\text{tile}})$$

第二步重缩放并累加平移指数和。利用指数拆项恒等式 $e^{s_k - m_{\text{new}}} = e^{m_{\text{old}} - m_{\text{new}}} e^{s_k - m_{\text{old}}}$，重缩放公因子 $\alpha = e^{m_{\text{old}} - m_{\text{new}}}$ 可直接提到历史求和号之外，从而无需回看已被丢弃的历史原始分数：

$$\ell_{\text{new}} = e^{m_{\text{old}} - m_{\text{new}}} \ell_{\text{old}} + \sum_{c=1}^{B_c} e^{s_c - m_{\text{new}}}$$

由于 $m_{\text{new}} \ge m_{\text{old}}$ 且 $m_{\text{new}} \ge s_c$，上式中所有指数自变量均满足 $\le 0$，函数值严格落在 $(0, 1]$ 安全区间内，彻底杜绝了半精度或单精度指数上溢。

第三步同步重缩放历史部分输出向量并累加当前分块贡献。记当前块平移后的未归一化权重行向量为 $P_{\text{tile}} = (e^{s_1 - m_{\text{new}}}, \dots, e^{s_{B_c} - m_{\text{new}}}) \in \mathbb{R}^{1 \times B_c}$，对历史分子 $O_{\text{old}}$ 乘上同一重缩放因子 $\alpha$ 对齐指数基准，再加上局部矩阵乘积 $P_{\text{tile}} V_{\text{tile}}$：

$$O_{\text{new}} = e^{m_{\text{old}} - m_{\text{new}}} O_{\text{old}} + P_{\text{tile}} V_{\text{tile}}$$

当内层循环扫完最后一块键值分块时，$m_{\text{last}}$ 恰好等于整行全局最大值，寄存器中的 $O_{\text{last}}$ 与 $\ell_{\text{last}}$ 分别为对齐到全局最大值的精确分子与分母。此时在循环尾声执行一次逐元素除法 $O_{\text{final}} = O_{\text{last}} / \ell_{\text{last}}$，所得输出与标准三步注意力在代数上严格恒等。两类执行路径在存储层次上的数据流对比如图所示。

![标准三步注意力反复读写片外二次方中间矩阵，而 FlashAttention 将查询块与在线统计量常驻片上流式重缩放键值块。](fig/flash_dataflow.svg){width=92%}

将单行递推沿查询行方向打包为高度 $B_r$ 的二维数据块（典型取值为 $B_r = 128, B_c = 64$ 或 $128$），即得到 FlashAttention 前向核函数的执行结构。每个线程块认领一块尺寸为 $B_r \times d$ 的查询子块 $Q_i$，仅从 HBM 读入一次并常驻片上存储，同时在寄存器内维护长度为 $B_r$ 的统计向量 $(m_i, \ell_i)$ 与尺寸为 $B_r \times d$ 的单精度输出累加块 $O_i$。内层循环顺序流式加载第 $j$ 个键值块 $K_j, V_j \in \mathbb{R}^{B_c \times d}$ 至片上 SRAM，调用张量核心在片上算出 $S_{ij} = Q_i K_j^\top / \sqrt{d} \in \mathbb{R}^{B_r \times B_c}$，在寄存器内更新 $(m_i, \ell_i)$ 并把 $P_{ij} V_j$ 重缩放累加进 $O_i$，待循环结束后统一除以 $\ell_i$ 并一次性写回 HBM。

设单个计算核心可用于暂存分块的片上 SRAM 容量为 $M$ 个元素，分块宽度取 $B_r = \Theta(M / d), B_c = \Theta(M / d)$。外层共有 $T_r = \lceil N / B_r \rceil$ 个查询分块，$Q$ 与 $O$ 各自仅读写一次（合计 $2 N d$ 个元素）；每个查询分块的内层循环顺序流式读取 $K, V$ 各一遍，累计读取键值元素总数为 $T_r \cdot 2 N d = \Theta(N^2 d^2 / M)$。相较标准注意力的 $\Theta(N d + N^2)$ 传输量，FlashAttention 将空间复杂度由 $O(N^2)$ 严格降至 $O(N d)$（单头 2 GiB 中间显存直接归零），并按 $M / d^2$ 比例缩减 HBM 读写流量；在典型单核共享内存 $M \approx 96\text{ KiB}$（49152 个半精度元素）且 $d = 128$（$d^2 = 16384$）的条件下，片外显存总传输字节数下降约一个数量级，带来数倍端到端实测加速[^746-fa-bwd]。下面的 `online_softmax_tile_step` 函数给出了单行在线重缩放的完整计算过程。

```python
def online_softmax_tile_step(m_old, l_old, o_old, scores, v_tile):
    """在单个查询行上结合当前键值分块分数执行一步在线 Softmax 与部分输出重缩放。"""
    m_tile = max(scores)
    if m_tile == -float("inf"):
        return m_old, l_old, o_old
    m_new = max(m_old, m_tile)
    alpha = math.exp(m_old - m_new) if m_old > -float("inf") else 0.0
    p_row = [math.exp(s - m_new) for s in scores]
    l_new = alpha * l_old + sum(p_row)
    o_new = [
        alpha * o_old[p] + sum(p_row[c] * v_tile[c][p] for c in range(len(scores)))
        for p in range(len(o_old))
    ]
    return m_new, l_new, o_new
```

在非整除边角尺寸 $N_q = 77, N_{kv} = 93, d = 32$ 且分块取 $B_r = 16, B_c = 24$ 时，该分块在线算法与标准全量注意力的最大逐元素绝对误差仅为 $1.67 \times 10^{-16}$（达到双精度浮点机器舍入极限）；在 $N = 256, d = 16, B_r = B_c = 64$ 的配置下，HBM 读写元素总数直接降至标准三步实现的七分之一。

[^746-milakov-2018]: 单遍同时更新行最大值与平移指数分母的在线安全 Softmax 算法由 Maxim Milakov 与 Natalia Gimelshein 于 2018 年在技术报告《Online normalizer calculation for softmax》中提出，将传统安全 Softmax 对内存的三遍扫描压缩至两遍。

[^746-dao-fa1-2022]: FlashAttention 由 Tri Dao、Daniel Y. Fu、Stefano Ermon、Atri Rudra 与 Christopher Ré 于 2022 年在论文《FlashAttention, Fast and Memory-Efficient Exact Attention with IO-Awareness》中提出，首次将片外显存与片上存储间的精确读写字节数作为核心目标并在零近似前提下消除了 $N \times N$ 注意力矩阵落地。

[^746-fa-bwd]: 在训练反向传播阶段，FlashAttention 前向仅额外写出长度为 $N$ 的对数指数和向量 $L = m_{\text{last}} + \ln \ell_{\text{last}}$（占用 $O(N)$ 空间），反向扫描时利用片上重算的 $S_{ij}$ 由 $P_{ij} = \exp(S_{ij} - L_i)$ 即时恢复局部权重；以少量张量核心重算换取零 $N \times N$ 矩阵读写后，反向墙钟耗时反而显著缩短。

## 因果掩码三区剪枝与解码并行切分归约

自回归大语言模型在预填充阶段与逐词元解码阶段具有截然不同的张量形状，分别催生了因果掩码整块跳过剪枝与沿键值序列维并行切分两项关键改造，两者的分块执行机制如图所示。

![预填充因果掩码按二维分块坐标跳过严格上三角区域，解码阶段沿长键值序列维切分并发扫描再按对数指数和权重精确合并。](fig/causal_flash_decoding.svg){width=92%}

在训练与预填充阶段，$N_q = N_{kv} = N$ 且带有下三角因果掩码。若把全部 $T_r \times T_c$ 个分块都读入片上算完 $Q_i K_j^\top$ 再逐元素置 $-\infty$，近半数带宽与算力都会消耗在恒为零权重的上三角区。借助二维分块坐标的规整边界，核函数在内层循环入口比较查询行块的全局下标区间 `[q_start, q_end - 1]` 与键值列块的全局下标区间 `[k_start, k_end - 1]`，即可将网格划分为三类区域。第一类满足 `k_start > q_end - 1`，整个分块位于严格上三角未来区，循环直接跳过，零显存读取且零矩阵乘；第二类满足 `k_start <= q_end - 1` 且 `k_end - 1 > q_start`，属于跨越主对角线的 $O(N / B)$ 个边界块，仅在这类块内才生成布尔条件 `c <= r` 填充 $-\infty$；第三类满足 `k_end - 1 <= q_start`，整块位于严格下三角合法区，完全免去逐元素比较指令而全速运行张量核心矩阵乘。`flash_attention_tiled` 内层循环入口直接体现了这一剪枝逻辑：

```python
        for k_start in range(0, n_kv, bc):
            if causal and k_start > q_end - 1:
                skipped_tiles += 1
                continue
            k_end = min(k_start + bc, n_kv)
            cur_bc = k_end - k_start
            k_tile = [K[k_start + c][:] for c in range(cur_bc)]
            v_tile = [V[k_start + c][:] for c in range(cur_bc)]
            hbm_elems += 2 * cur_bc * d
            is_diag_tile = causal and (k_end - 1 > q_start)
```

以 $N = 128$、分块 $B_r = B_c = 16$ 构成的 $8 \times 8 = 64$ 分块网格为例，严格上三角的 $8 \times 7 / 2 = 28$ 个分块被直接整块跳过；当序列长度 $N$ 增至数万时，跳过比例趋近二分之一，在严格保持因果语义的同时省去近半数键值搬运与矩阵运算。

步入自回归逐词元解码（decoding）阶段后，每个请求单步仅输入最新生成的 1 个词元作为查询向量，故 $N_q = 1$，而历史键值缓存长度 $N_{kv}$ 可达数万至十余万。倘若沿用预填充按“批次大小 $\times$ 注意力头数 $\times \lceil N_q / B_r \rceil$”划分线程块的方式，在批次为 1、键值头数为 8 的低延迟服务下，整张加速卡总共只能启动 8 个线程块。现代服务器图形处理器拥有上百个流式多处理器（streaming multiprocessor，简称 SM，具备独立指令调度器、寄存器文件与共享内存的硬件并行核心），仅启动 8 个线程块意味着超过九成 SM 与显存请求队列闲置，仅有的 8 个核心串行遍历长键值缓存，显存带宽利用率严重不足。

为补齐长上下文解码的硬件并发度，Flash-Decoding 沿键值序列维实施切分并行归约[^746-flash-decoding-2023]（与 7.4.2 沿矩阵乘归约维切分的 Split-K 思路相通，并将线性累加推广为非线性统计量合并）。系统将长度为 $N_{kv}$ 的历史键值缓存均匀切分为 $S$ 段互不重叠的子区间，使全卡并发线程块数放大 $S$ 倍以铺满全部 SM；第 $k$ 个线程块独立扫描第 $k$ 段键值切片，通过在线 Softmax 算出局部归一化输出向量 $O_k$、局部最大值 $m_k$ 与局部平移指数和 $\ell_k$。

将 $S$ 份局部结果无损合并为全局精确输出的代数基础，是在线统计量在对数指数和（log-sum-exp，简称 LSE，定义为 $\ln \sum e^{s_j}$ 以紧凑表征分区未平移总指数权重的标量统计量）空间上的结合律。第 $k$ 段原始分数的真实指数总和为 $\sum_{j \in \text{段 } k} e^{s_j} = e^{m_k} \ell_k = e^{\text{lse}_k}$，其中局部对数指数和 $\text{lse}_k = m_k + \ln \ell_k$；取 $m_{\text{all}} = \max_k \text{lse}_k$，即可数值稳定地算出全局对数指数和 $\text{lse}_{\text{all}} = m_{\text{all}} + \ln \sum_{k=1}^{S} e^{\text{lse}_k - m_{\text{all}}}$。由于 $O_k = e^{-\text{lse}_k} \sum_{j \in \text{段 } k} e^{s_j} V_j$，第二阶段轻量归约核函数只需按权重 $w_k = e^{\text{lse}_k - \text{lse}_{\text{all}}}$ 计算加权和 $\sum_{k=1}^{S} w_k O_k$，局部归一化因子 $e^{-\text{lse}_k}$ 便与 $e^{\text{lse}_k}$ 精确抵消。下面的 `merge_flash_decoding_splits` 函数实现了这一合并规则。

```python
def merge_flash_decoding_splits(partials):
    """按对数指数和状态精确合并多个键值段算出的 (O_k, m_k, l_k)。"""
    d = len(partials[0][0])
    lses = [m_k + math.log(l_k) for _, m_k, l_k in partials]
    m_all = max(lses)
    lse_all = m_all + math.log(sum(math.exp(v - m_all) for v in lses))
    out = [0.0] * d
    for (o_k, _, _), lse_k in zip(partials, lses):
        w = math.exp(lse_k - lse_all)
        for p in range(d):
            out[p] += w * o_k[p]
    return out
```

每个切分段向 HBM 写出的中间数据仅含一个 $d$ 维向量 $O_k$ 与一个标量 $\text{lse}_k$，当 $S$ 取数十至上百时，归约合并耗时微乎其微，却能将长上下文小批次解码的显存带宽充分调动起来。

[^746-flash-decoding-2023]: Flash-Decoding 由 Tri Dao、Daniel Haziza、Francisco Massa 与 Grigory Sizov 于 2023 年在技术报告《Flash-Decoding for long-context inference》中提出，借助对数指数和结合律使小批次长序列解码吞吐提升数倍至八倍。

## 新一代异步流水、低精度量化与头组打包

初代 FlashAttention（简称 FA-1）移除了片外显存带宽瓶颈后，在服务器图形处理器（如英伟达 A100）上的实测算力利用率仅达张量核心理论峰值的 25% 至 40%，明显低于通用矩阵乘的 70% 至 80%。FlashAttention-2（简称 FA-2）针对指令管线停顿实施了三项重构，将同代硬件利用率推升至 50% 至 73%[^746-dao-fa2-2023]。第一项是翻转内外层循环，FA-1 外层遍历键值块、内层遍历查询块，迫使内层每步反复向 HBM 读写部分输出 $O_i$ 与统计量；FA-2 翻转为外层（及并行线程块）遍历查询块 $Q_i$、内层顺序扫描键值块 $K_j, V_j$，使累加器 $O_i$ 全程驻留寄存器且仅在尾声写回 HBM 一次。第二项是削减非矩阵乘指令，现代加速卡上张量核心矩阵吞吐比通用向量算术逻辑单元高十余倍，比负责计算超越函数 `exp` 的多功能特殊函数单元（special function unit，简称 SFU，执行指数、对数与平方根倒数等超越函数的专用硬件管线）高数十倍；FA-2 在内循环中全程保留未归一化分子，把向量除法推迟到循环结束后仅执行一次，并将反向所需状态合并为单一向量 $L = m + \ln \ell$。第三项是把查询块维 $T_r = \lceil N_q / B_r \rceil$ 纳入网格并行，同时将单线程块内的线程束分工由“切分键矩阵”（每步需写共享内存并同步归约 $P V$）改为“切分查询矩阵”（4 个线程束各自独占一部分查询行并共享片上 $K_j, V_j$），实现块内线程束零跨束归约通信。

当硬件演进至配备异步引擎的英伟达 Hopper 与 Blackwell 架构（底层原语见 5.3.3 与 7.4.2）时，按同步节拍交替执行矩阵乘与指数运算的 FA-2 在 H100 上仅达理论算力的 35% 左右。FlashAttention-3（简称 FA-3）结合异步硬件管线与低精度量化完成了三项深层演进，将 H100 算力利用率拉升至约 75%[^746-shah-fa3-2024]。

首先是线程束角色分化（warp specialization，将同一线程块内的不同线程束固定分配为专职数据搬运或专职算术计算以消除指令混排干扰的微架构调度技术）。专职生产者线程束不执行任何算术运算，甚至主动将多余物理寄存器配额转让给消费者，专门依据硬件满空事务屏障驱动张量内存加速器（tensor memory accelerator，简称 TMA，按多维张量坐标在片外 HBM 与片上 SRAM 间后台搬运数据块的专用硬件引擎）将后续 $K_{j+1}, V_{j+1}$ 预取至片上环形缓冲区；消费者线程束组则利用宽裕的寄存器空间专职发射异步线程束组矩阵乘累加指令（warpgroup matrix multiply-accumulate，指令助记符 `WGMMA`，由 4 个连续线程束协作异步驱动张量核心的矩阵指令）。

其次是双消费者组乒乓重叠流水，其时间轴相位交错机制如图所示。由于张量核心与 SFU 在硅片上是两套独立执行管线，FA-3 在单个线程块内部署两组消费者线程束组，借命名同步屏障令两者相位错开半拍，当消费者组一占满张量核心执行矩阵乘时，消费者组二恰好在 SFU 上执行上一块分数的指数与在线重缩放；下一拍两组互换执行单元，同时在单组内部把第 $j+1$ 步分数计算 $Q K_{j+1}^\top$ 与第 $j$ 步值乘加 $P_j V_j$ 二级交叠，从而将非矩阵乘 Softmax 周期隐藏在张量核心矩阵乘背后。

![生产者线程束驱动张量内存加速器后台环形预取键值块，两组消费者线程束组错开半拍乒乓重叠张量核心矩阵乘与特殊函数单元指数重缩放。](fig/fa3_pingpong.svg){width=92%}

最后是面向 8 位浮点（FP8）低精度注意力的分块尺度解耦与非相干随机正交处理。新一代加速卡的 FP8 张量核心吞吐是半精度的 2 倍，但大模型激活中存在幅度高出正常维度数十倍的通道级离群值，直接按全张量单一尺度量化为 E4M3 格式会导致正常通道大面积下溢归零。FA-3 一方面为各数据分块维护独立的细粒度缩放系数并直接吸收进在线 Softmax 指数步中；另一方面利用内积在正交变换下的不变性，对任意满足 $R R^\top = I$ 的 $d \times d$ 正交矩阵 $R$，恒有 $(Q R)(K R)^\top = Q (R R^\top) K^\top = Q K^\top$。核函数在量化前先在片上对 $Q$ 与 $K$ 同步乘以由随机正负号对角阵 $D$ 与沃尔什阿达玛变换矩阵 $H$ 复合的结构化正交阵 $R = \frac{1}{\sqrt{d}} H D$（仅需 $O(d \log d)$ 次寄存器加减法），将尖锐离群能量均匀摊平至全部 $d$ 个通道，使 FP8 量化均方根误差下降近 3 倍。三代核函数的核心微架构差异汇总如下表。

| 对比维度 | FlashAttention-1 | FlashAttention-2 | FlashAttention-3 |
| --- | --- | --- | --- |
| 循环内外层顺序 | 外层键值块、内层查询块，反复读写部分输出 $O$ | 外层查询块、内层键值块，$O$ 驻留寄存器仅写回一次 | 外层查询块配合持久化动态任务队列调度 |
| 块内线程束分工 | 切分键矩阵 $K$，每步经共享内存同步汇总 $P V$ | 切分查询矩阵 $Q$ 共享 $K, V$，寄存器独立累加零通信 | 分化为驱动 TMA 的生产者束与双组消费者线程束组 |
| 访存与计算重叠 | 同步加载等待屏障，串行交替执行矩阵乘与指数 | 多缓冲预取，单组内串行交替执行矩阵乘与指数 | TMA 事务屏障环形预取，双消费者组乒乓重叠矩阵与指数 |
| 非矩阵乘开销控制 | 内循环每步除以 $\ell_{\text{new}}$，分别存 $m$ 与 $\ell$ | 延迟除法至循环尾声执行一次，合并存单一状态 $L$ | 异构管线并发掩盖指数周期，在线吸收分块量化尺度 |
| 精度与峰值利用率 | 半精度，A100 实测达峰值算力 25% 至 40% | 半精度，A100 达 50% 至 73%（H100 约 35%） | 支持半精度与阿达玛旋转 FP8，H100 达约 75% |

在微架构流水之外，注意力头拓扑演进同样重塑了核函数的数据布局。早期多头注意力（multi-head attention，简称 MHA，查询头数 $H_q$ 与键值头数 $H_{kv}$ 一一对应的标准结构）在长序列解码时受困于庞大的键值缓存读取流量；现代主流大模型普遍改用分组查询注意力（grouped-query attention，简称 GQA，将 $H_q$ 个查询头均分为 $H_{kv}$ 组并令每组 $G = H_q / H_{kv}$ 个查询头共享同一对键值头的注意力结构；$H_{kv} = 1$ 时称为多查询注意力 MQA）[^746-ainslie-gqa-2023]，把键值缓存容量与理论最小读取量压缩至 $1 / G$。

但在单步解码 $N_q = 1$ 时，若核函数仍按单个查询头划分线程块，单头查询乘键分块 $q_h K_j^\top$ 会退化为矩阵向量乘（general matrix-vector multiplication，简称 GEMV），既无法填满要求左操作数至少 16 至 64 行的张量核心矩阵指令，又迫使同组 $G$ 个线程块重复从显存加载同一份 $K_j, V_j$，算术强度低至约 1 FLOP/Byte。工程上的解法是实施头组打包（head-group packing），其矩阵化折叠前后的对比如图所示。

![未打包逐头解码将同一键值块重复读取多次并退化为向量乘，头组打包将同组查询头折叠成二维矩阵块驱动张量核心并成倍提升算术强度。](fig/gqa_packing.svg){width=92%}

由于同组 $G$ 个查询头共享完全相同的 $K_j, V_j$，核函数在进入内循环前直接在内存视图上将同组 $G$ 个查询向量（结合投机解码验证 $N_q$ 个候选词元时则为 $G \cdot N_q$ 行）沿行维紧密拼成 $G \times d$ 的二维矩阵块 $Q_{\text{group}}$，交由同一线程块处理。如此只需从 HBM 加载一次 $K_j, V_j$ 至片上 SRAM，即可调用张量核心执行 $(G \times d) \times (d \times B_c)$ 矩阵乘算出全部 $G$ 个头的分数并完成值矩阵乘累加。下面的 `gqa_packed_arithmetic_intensity` 函数核算了打包前后的算术强度变化。

```python
def gqa_packed_arithmetic_intensity(n_qh, n_kvh, bc, d, elem_bytes=2):
    """对比解码阶段单个键值块上逐头计算与 GQA 头组打包的算术强度。"""
    g = n_qh // n_kvh
    flops = 2 * (2 * g * bc * d)
    unpacked_b = g * (2 * d + 2 * bc * d) * elem_bytes
    packed_b = (2 * g * d + 2 * bc * d) * elem_bytes
    return {
        "group_size": g,
        "unpacked_ai": round(flops / unpacked_b, 3),
        "packed_ai": round(flops / packed_b, 3),
    }
```

取主流开源模型典型的 $H_q = 32, H_{kv} = 4$（组大小 $G = 8$）、$B_c = 128, d = 128$、半精度 2 字节计算，未打包逐头解码算术强度仅为 0.992 FLOP/Byte，头组打包后直接升至 7.529 FLOP/Byte（提升 7.59 倍），使解码核函数重新回到张量核心的高吞吐轨道。

[^746-dao-fa2-2023]: FlashAttention-2 由 Tri Dao 于 2023 年提出并发表于 ICLR 2024（《FlashAttention-2, Faster Attention with Better Parallelism and Work Partitioning》），系统解决了初代核函数部分输出频繁写回、非矩阵乘指令占比高与跨束共享内存归约开销大的瓶颈。

[^746-shah-fa3-2024]: FlashAttention-3 由 Jay Shah、Ganesh Bikshandi、Ying Zhang、Vijay Thakkar、Pradeep Ramani 与 Tri Dao 发表于 NeurIPS 2024（《FlashAttention-3, Fast and Accurate Attention with Asynchrony and Low-precision》），融合了 TMA 异步预取、双组乒乓重叠与阿达玛旋转 FP8 分块量化。

[^746-ainslie-gqa-2023]: 分组查询注意力由 Joshua Ainslie 等人于 2023 年在论文《GQA, Training Generalized Multi-Query Transformer Models from Multi-Head Checkpoints》中确立，现已成为现代大语言模型压缩键值缓存带宽需求的标准架构。

## 变长动态调度、块稀疏缓存与线性注意力变体

在真实训练集群与在线推理服务中，输入请求远非长度划一的稠密方阵，注意力核函数需要在动态负载均衡、分页稀疏寻址与亚二次方结构变体三个方向上协同演进。前两项机制的工作原理如图所示。

![降序动态任务队列利用零碎轻块填平变长因果序列尾块时间差，分页块稀疏键值缓存通过块级摘要粗筛整页跳过无关历史区间。](fig/varlen_sparse_kv.svg){width=92%}

第一个现实挑战是因果掩码三角形工作量与无填充变长序列拼接叠加引发的 SM 负载失衡。因果掩码剪枝后，同一序列顶部第 0 号查询块仅需扫描 1 个对角键值块，而底部最后一个查询块必须扫完从头至尾全部 $T_c$ 个键值块，首尾单块耗时相差 $T_c$ 倍。训练与连续批处理推理为消除短样本补零浪费，常将同一批次内长短悬殊的多条样本（如长度分别为 64、256、128 与 512 乃至 32768）无缝拼成一维紧致词元流，仅用累积长度偏移数组 `cu_seqlens` 标记样本边界。若按样本与行块自然顺序静态轮转派发，部分 SM 会分到短样本与顶部轻块而早早空闲，少数 SM 则在末尾独自消化超长样本底部的重负载块，形成拖慢全卡完工时间的长尾波次。

消除尾块等待有两类经典调度方案。在单条长因果序列内，可采用零同步开销的首尾折叠配对，将扫描 1 块的第 0 行块与扫描 $T_c$ 块的倒数第 1 行块捆绑为同一工作单元（合计恒为 $T_c + 1$ 块），使各工作单元负载严格拉平；在跨样本变长批次下，则按每个查询块实际需扫描的有效键值块数执行最长处理时间优先（longest-processing-time-first，简称 LPT，按任务预估耗时从大到小排序优先派发重任务以最小化并行完工时间的经典调度策略），配合全局原子计数器由空闲 SM 动态认领，让重块在启动初期并发消化，用零碎轻块在尾声自动填平各核心时间差。下面的 `schedule_causal_work_tiles` 函数对比了静态轮转与降序派发的负载峰值。

```python
def schedule_causal_work_tiles(seq_lens, br, bc, num_sms):
    """对比变长因果注意力分块在顺序静态分配与按工作量降序动态派发下的负载峰值。"""
    work_costs = []
    for seq_len in seq_lens:
        num_q_tiles = math.ceil(seq_len / br)
        for q_blk in range(num_q_tiles):
            q_end = min((q_blk + 1) * br, seq_len)
            # 因果掩码下第 q_blk 个查询块仅需扫描列起点不超过 q_end - 1 的键值分块
            active_kv_tiles = math.ceil(q_end / bc)
            work_costs.append(active_kv_tiles)

    # 朴素顺序轮转分配容易使长序列底部重负载分块扎堆落在少数计算核心上
    naive_loads = [0] * num_sms
    for idx, cost in enumerate(work_costs):
        naive_loads[idx % num_sms] += cost

    # 按有效键值块数降序排列并动态派发给当前累计负载最轻的计算核心
    dynamic_loads = [0] * num_sms
    for cost in sorted(work_costs, reverse=True):
        lightest_sm = min(range(num_sms), key=lambda s: dynamic_loads[s])
        dynamic_loads[lightest_sm] += cost

    return {"naive_max": max(naive_loads), "dynamic_max": max(dynamic_loads), "ideal_avg": sum(work_costs) / num_sms}
```

第二个演进方向是面向数十万词元超长上下文的分页存储与块稀疏键值缓存。动态推理服务借鉴操作系统虚拟内存分页机制（见 4.1.9），把键值缓存切分为固定词元数（如每页 16、64 或 128 个词元）的非连续物理显存页，由块页表 `block_table` 维护逻辑页到物理页基址的映射（系统级缓存管理见 8.2.2），核函数内循环只需先查页表间接寻址即可流式加载。进一步观察超长上下文的注意力分布可以发现，绝大部分权重高度聚集在序列起始锚点词元、近期滑动窗口以及少数高相关语义片段上。若按单个词元做非结构化稀疏收集，零散随机访存会破坏 128 字节合并事务并令张量核心失效；块稀疏键值缓存将稀疏筛选粒度与内循环分块宽度 $B_c$ 严格对齐，先为每个历史页维护轻量块级摘要（如页内通道极值包围盒或均值代表向量），解码前以不足总计算量 1% 的粗筛挑出高分活跃页列表，随后内循环仅遍历活跃页表而整页跳过九成以上无关历史块，兼顾了数倍显存带宽缩减与页内满速稠密矩阵乘。

第三个演进方向是注意力变体即时编译模板与分块线性注意力。围绕标准点积分数，模型架构衍生出线性距离惩罚偏置、对数几率软上限截断 $c \cdot \tanh(S_{ij} / c)$、局部滑动窗口 $|i - j| \le W$，以及前置融合旋转位置编码（rotary position embedding，简称 RoPE，通过对查询与键向量特征对施加位置相关二维旋转注入相对位置信息的编码变换）和查询键均方根层归一化（root mean square layer normalization，简称 RMSNorm，按向量均方根缩放元素而省略均值中心化的轻量归一化算子）。衔接 7.4.5 的编译期元编程机制，现代块级模板框架（如 FlexAttention 与 FlashInfer）固化分块在线 Softmax 骨架，仅暴露定义逐元素分数修正的 `score_mod` 与定义二维可见性的 `mask_mod` 两个钩子；即时编译器将用户公式直接内联进张量核心输出寄存器槽位实现零显存往返，并由 `mask_mod` 预生成块级稀疏跳块表。

更进一步，以线性注意力、门控线性注意力（gated linear attention，简称 GLA，在无归一化线性关联中引入数据依赖衰减门控的亚二次方序列结构）及状态空间对偶模型（如 Mamba-2）为代表的架构彻底去除了非线性行指数归一化[^746-yang-gla-2024]。若完全按自回归递推式 $H_t = \gamma_t H_{t-1} + k_t v_t^\top \in \mathbb{R}^{d \times d}, o_t = H_t^\top q_t$ 逐词元串行更新状态矩阵 $H_t$，复杂度虽降至线性的 $O(N d^2)$，但 $N$ 步串行依赖无法调用张量核心；若完全展开为全局并行矩阵形式，计算量又退回 $O(N^2 d)$。现代核函数采用分块并行前缀递推统一了两者，其数据通路如图所示。长序列按宏块长度 $C$（如 64 或 128）切分为 $N / C$ 个宏块，宏块之间仅对 $d \times d$ 紧凑状态矩阵 $H_{[c]}$ 执行快速前缀传递；在每个宏块内部则同时调用张量核心并行算出跨块历史贡献 $Q_{[c]} H_{[c-1]}$ 与完全驻留片上 SRAM 的 $C \times C$ 块内局部因果贡献 $((Q_{[c]} K_{[c]}^\top) \odot M) V_{[c]}$，在保持 $O(N C d + N d^2)$ 线性渐近复杂度的同时充分释放张量核心矩阵吞吐。

![分块并行线性注意力在宏块之间传递紧凑状态矩阵，同时在宏块内部调用张量核心并行计算跨块历史贡献与块内局部因果贡献。](fig/chunk_linear_attn.svg){width=92%}

[^746-yang-gla-2024]: 分块并行线性注意力与状态空间对偶核函数由 Songlin Yang 等人关于门控线性注意力（ICML 2024，《Gated Linear Attention Transformers with Hardware-Efficient Training》）及 Tri Dao 与 Albert Gu 关于 Mamba-2（ICML 2024）的工作系统确立。

## 持久化巨型核函数与多层图空间核函数超优化

经过前述多轮核函数内优化后，在多卡张量并行的小批次低延迟解码场景下，单个核函数的设备执行耗时往往被压缩至 3 至 10 微秒，端到端延迟瓶颈随之转移到核函数之间的切换间隙上。标准 Transformer 解码层每前向走过一层，需依次串行发射输入 RMSNorm、查询键值投影、位置编码与缓存写入、分段解码注意力、对数指数和归约、输出投影、跨卡全归约集合通信、后归一化及门控前馈网络等十余个细粒度核函数，引发三重系统损耗。其一是全局隐式屏障带来的尾块排空空泡，即便使用设备执行图捕获（见 7.4.4 与 8.2.2）省去主机驱动下发开销，前一个核函数只要剩最后一个 SM 上的尾块未排空，后一个核函数就无法提前占核运行；其二是刚在片上算出的小尺寸中间激活因核函数退出被迫写回 HBM，数微秒后又被下一核函数重读；其三是独立通信核函数割裂了本地计算流水。

沿着 7.4.4 的持久化网格路线，现代推理核函数从单算子持久化注意力迈向了融合整层乃至整网的持久化巨型核函数（persistent megakernel，按物理核心数启动唯一常驻内核并借片上依赖同步跨算子调度的全层融合执行架构），其与多层核函数超优化的协同结构如图所示。

![持久化巨型核函数依托片上原子到达计数器实现跨算子与跨卡通信的分块级接力，多层超优化器跨三层图空间搜索并用有限域指纹校验等价性。](fig/megakernel_superopt.svg){width=92%}

在单算子持久化注意力核函数中，系统按物理 SM 总数（如 H100 的 132 个核心）启动等量常驻工作块，通过全局任务描述符队列把分块预填充与单步解码两类异构任务混编拉取，消除了两次独立发射的波次空泡。全层持久化巨型核函数更进一步，将整层乃至数十层网络算子与跨卡通信全部编译进单一常驻设备核函数，依靠驻留在二级缓存或共享内存中的轻量级原子到达计数器协调跨算子数据依赖。当前序查询键值投影的某个线程块刚算出前 128 个通道分块写入二级缓存并将就绪计数器加一时，下游位置编码与注意力工作块无需等待整张投影矩阵算完，即可直接从二级缓存消费该活跃分块，一举省去全局屏障等待与 HBM 往返；结合多卡高速互联（如 NVLink）的对称显存直通指针，工作线程束算出输出投影局部块后直接在核内通过远端存储指令推送至相邻加速卡，令多卡全归约通信重叠在本地矩阵分块计算之下。与之伴随的工程权衡在于，合并异构算子会按最高分支水位占用线程物理寄存器并增大指令缓存压力，因此对跨层分块切分与寄存器配额平衡提出了极高要求。

手工推导此类跨层融合与在线重缩放面临陡峭的复杂度壁垒，而基于固定重写规则的传统编译器（见 7.3.1 至 7.3.5）通常先划定静态核函数边界再做局部循环调度，难以自动跨越全局归约边界发明新算法。以 Mirage 为代表的核函数超优化（kernel superoptimization，不依赖人工启发式重写规则而在语义等价约束下系统搜索最优底层核函数实现的编译优化方法）突破了这一局限[^746-wu-mirage-2025]。Mirage 将复合张量子图建模为三层嵌套计算图空间（称为 $\mu\text{Graph}$），顶层内核级图描述驻留片外 HBM 的全尺寸张量与跨算子融合边界，中层线程块级图定义片上 SRAM 的流式分块循环与跨迭代在线累加器，底层线程级图刻画私有寄存器内的标量代数与延迟缩放，并在三层空间联合枚举数以百万计的代数重排候选图。

在百万级候选图中判定候选分块图与原始参考图是否严格等价是超优化的核心瓶颈。若调用通用可满足性模理论（satisfiability modulo theories，简称 SMT，结合布尔可满足性与代数背景理论判定逻辑公式真伪的形式化自动推理框架）求解器逐一做符号证明，单个候选图耗时数秒至数分钟，无法支撑大规模搜索；若直接代入随机浮点数比对数值误差，由于浮点加乘法不满足严格结合律与分配律，分块重排正常的 $10^{-6}$ 至 $10^{-3}$ 舍入漂移会导致等价图被误判淘汰或边界错误图漏网。Mirage 采用有限域概率指纹等价校验破解了这一难题，依据多项式恒等测试中的 Schwartz-Zippel 引理，校验器在筛选阶段彻底避开浮点数，改在模大素数 $p$ 的有限域 $\mathbb{Z}_p$ 整数环上抽样求值（一元非线性原语映射为同输入必同输出的未解释随机查表）。模素数整数加乘法满足零舍入误差的精确结合律与分配律，两组随机整数输入在微秒级时间内算出输出余数指纹后，只要任一位置不等即可断定代数不等价并当场剔除；多组指纹全吻合时漏判概率指数级趋近于零，仅极少数胜出候选图才进入最终符号边界核验与硬件实测择优。

以前置 RMSNorm 接线性投影 $y = \frac{x}{\sqrt{\frac{1}{d_{\text{in}}}\sum_{k=1}^{d_{\text{in}}} x_k^2 + \epsilon}} W$ 为例，传统单层编译需先扫完 $d_{\text{in}}$ 维求出均方根写回归一化激活，再启动矩阵乘；超优化器在块级与线程级图空间利用乘法对加法的分配律 $\sum_{k} (c \cdot x_k) W_{kj} = c \sum_{k} x_k W_{kj}$，发掘出单遍沿 $d_{\text{in}}$ 分块同步累加平方和与未缩放矩阵内积、直至循环末尾再统一乘以均方根倒数的跨归约延迟融合核函数（同一延迟缩放还可直接推迟至注意力 $Q K^\top$ 分数步）。下面的 `fused_rmsnorm_linear_tiled` 与 `verify_fusion_fingerprint_mod_p` 演示了该单遍分块融合算法及模素数 65521 的概率指纹核验。

```python
def fused_rmsnorm_linear_tiled(x_vec, weight_mat, tile_k, eps=1e-6):
    """在单遍分块循环内同步累加平方和与未归一化点积，延迟至循环末尾统一除以均方根。"""
    d_in, d_out = len(x_vec), len(weight_mat[0])
    sq_sum = 0.0
    raw_out = [0.0] * d_out
    for k0 in range(0, d_in, tile_k):
        k1 = min(k0 + tile_k, d_in)
        x_tile = x_vec[k0:k1]
        sq_sum += sum(v * v for v in x_tile)
        for j in range(d_out):
            raw_out[j] += sum(x_tile[t] * weight_mat[k0 + t][j] for t in range(k1 - k0))
    inv_rms = 1.0 / math.sqrt(sq_sum / d_in + eps)
    return [v * inv_rms for v in raw_out]


def verify_fusion_fingerprint_mod_p(x_int, w_int, inv_rms_int, tile_k, prime=65521):
    """在有限域 Z_p 上用概率指纹微秒级核验跨归约边界延迟缩放与双遍参考图的代数等价性。"""
    d_in, d_out = len(x_int), len(w_int[0])
    # 参考内核级计算图先逐元素乘归一化因子，再做完整内积
    normed = [(v * inv_rms_int) % prime for v in x_int]
    ref_fp = [
        sum(normed[k] * w_int[k][j] for k in range(d_in)) % prime
        for j in range(d_out)
    ]
    # 候选分块融合图先分块累加线性内积，最后统一乘以标量因子
    cand_acc = [0] * d_out
    for k0 in range(0, d_in, tile_k):
        k1 = min(k0 + tile_k, d_in)
        for j in range(d_out):
            cand_acc[j] = (cand_acc[j] + sum(x_int[k] * w_int[k][j] for k in range(k0, k1))) % prime
    valid_fp = [(v * inv_rms_int) % prime for v in cand_acc]
    # 构造一个错误候选图（漏对第二个及之后分块施加归一化因子）验证指纹拦截
    buggy_fp = [
        (sum(x_int[k] * w_int[k][j] for k in range(min(tile_k, d_in))) * inv_rms_int
         + sum(x_int[k] * w_int[k][j] for k in range(min(tile_k, d_in), d_in))) % prime
        for j in range(d_out)
    ]
    return {"valid_match": valid_fp == ref_fp, "buggy_match": buggy_fp == ref_fp}
```

在 48 维输入、分块宽度 16 的双精度核验中，单遍延迟归一化融合与标准双遍浮点计算的最大逐元素绝对误差小于 $2 \times 10^{-15}$；而在有限域 $\mathbb{Z}_{65521}$ 上，合法跨归约融合图的整数指纹与双遍参考图完全一致，漏乘后续分块缩放因子的错误候选图则在单次整数取模比对中即被精准拦截。

从借单遍在线重缩放破除 $O(N^2)$ 片外显存墙的 FlashAttention，到依靠 TMA 异步预取、双组乒乓重叠与阿达玛正交旋转释放 FP8 矩阵算力的 FlashAttention-3，再到适配动态推理的降序负载均衡、分页块稀疏跳块、常驻持久化巨型核函数与多层有限域指纹超优化，注意力核函数的演进始终围绕“代数恒等重排与分层硬件微架构深度对齐”这一主轴展开。在大语言模型骨干网络中，与注意力层交替堆叠的另一类核心动态算子是由条件路由驱动的混合专家（MoE）层，下一小节 7.4.7 将继续沿着分块重排与负载均衡的脉络，深入剖析稀疏矩阵与混合专家派发合并核函数。

[^746-wu-mirage-2025]: Mirage 多层张量程序超优化器与持久化巨型核函数生成由 Mengdi Wu、Xinhao Cheng、Shengyu Liu 等人与 Zhihao Jia 于 2024 至 2025 年提出并发表于 OSDI 2025（《Mirage, A Multi-Level Superoptimizer for Tensor Programs》，arXiv 2405.05751）。

## 参考来源

| 来源 | 核心贡献与对应内容 |
| --- | --- |
| Maxim Milakov, Natalia Gimelshein, *Online normalizer calculation for softmax* (arXiv 1805.02867, 2018) | 单遍同时更新行最大值与平移指数分母和的在线安全 Softmax 递推规则 |
| Tri Dao, Daniel Y. Fu, Stefano Ermon, Atri Rudra, Christopher Ré, *FlashAttention: Fast and Memory-Efficient Exact Attention with IO-Awareness* (NeurIPS, 2022) | 片上分块在线重缩放部分输出累加器、HBM 读写复杂度 $\Theta(N^2 d^2 / M)$ 分析与反向重算机制 |
| Tri Dao, *FlashAttention-2: Faster Attention with Better Parallelism and Work Partitioning* (ICLR, 2024) | 内外循环翻转、延迟标量除法削减非矩阵乘开销、序列维并行与块内切分查询矩阵分工 |
| Jay Shah, Ganesh Bikshandi, Ying Zhang, Vijay Thakkar, Pradeep Ramani, Tri Dao, *FlashAttention-3: Fast and Accurate Attention with Asynchrony and Low-precision* (NeurIPS, 2024) | 生产者与消费者线程束角色分化、TMA 异步环形预取、双组乒乓重叠及阿达玛旋转 FP8 量化 |
| Tri Dao 等, *Flash-Decoding for long-context inference* (2023); Joshua Ainslie 等, *GQA* (EMNLP, 2023); Zihao Ye 等, *FlashInfer* (2025) | 解码键值序列维切分与对数指数和归约、GQA 头组打包矩阵化及分页块稀疏键值缓存模板 |
| Songlin Yang 等, *Gated Linear Attention Transformers with Hardware-Efficient Training* (ICML, 2024); Tri Dao, Albert Gu, *Transformers are SSMs* (ICML, 2024) | 分块并行线性注意力与状态空间对偶算子的跨宏块状态传递及块内张量核心矩阵化设计 |
| Mengdi Wu, Xinhao Cheng, Shengyu Liu 等, *Mirage: A Multi-Level Superoptimizer for Tensor Programs* (OSDI, 2025, arXiv 2405.05751) | 内核、线程块与线程三层计算图联合搜索、有限域概率指纹等价校验及持久化巨型核函数生成 |
