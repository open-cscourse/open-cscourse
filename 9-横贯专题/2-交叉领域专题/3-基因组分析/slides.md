# 基因组分析

## 高通量测序权衡：短读长与长读长的物理边界
<!-- 大纲 测序数据流与二级分析瓶颈 -->

![](fig/sequencing_short_vs_long.svg){width=54%}

- 二代短读长（Illumina SBS）：读长 100 至 300 bp、误码约 0.1%，但落入长重复区内部无法唯一消歧。
- 三代长读长（ONT / PacBio HiFi）：单分子读长 10 kbp 至 1 Mbp，跨越复杂重复区与大结构变异，伴随更高插入缺失与碱基识别算力压力。

## 人类 30x 全基因组二级流水线与数据搬运瓶颈

![](fig/secondary_pipeline_bottleneck.svg){width=54%}

- 人类参考基因组二比特编码仅 800 MB，但 30x 冗余采样产出 6.4 亿条读段、原始 FASTQ 高达 240 GB（膨胀 300 倍）。
- 端到端剖析表明碱基识别与读段映射合占 65% 至 80% 执行时间与主存带宽，是跨层加速的首要靶点。

## 种子-过滤-扩展架构与最小代表元稀疏索引
<!-- 大纲 读段映射与序列比对算法 -->

![](fig/seed_filter_extend_minimizer.svg){width=54%}

- 精确匹配会漏检真实突变，全基因组暴力动态规划需 $3.07 \times 10^{20}$ 单元（近百年耗时）。
- 滑动窗口 $(w, k)$-Minimizer 将索引压缩约 $2 / (w + 1)$ 并保序锚定；鸽巢原理 $e + 1$ 分段零漏报筛除逾 95% 假候选，总填表量削减逾 1400 万倍。

## FM-Index 压缩全文索引与反向精确查找

![](fig/fm_index_bwt_search.svg){width=54%}

- 借助 BWT 末列-首列保序映射（LF-Mapping），仅存压缩 BWT、累积频次表 $C$ 与检查点秩表 $\text{Occ}$，人类索引仅占 2 至 4 GiB。
- 反向查找步数严格为 $O(|P|)$，但每步大跨度伪随机跳转极易穿透末级缓存，呈延迟受限型随机 DRAM 访存。

## FM-Index 反向查找与鸽巢分段零漏报过滤实现

::: {.并排 left=55%}
```python
    for ch in reversed(pattern):
        if ch not in c_table:
            return []
        low = c_table[ch] + occ[ch][low]
        high = c_table[ch] + occ[ch][high]
        if low >= high:
            return []
    return sorted(sa[low:high])
```

- 从模式串最末字符向左逐字符迭代，常数步更新后缀数组半开区间 $[\text{low}, \text{high})$。
- 结合鸽巢原理将读段均分为 $e + 1$ 段分别做反向精确查找，严格保证编辑距离 $\le e$ 的真实位置零假阴性召回。
:::

## 带状仿射空位动态规划与波前加速机理

![](fig/banded_dp_wavefront.svg){width=54%}

- Gotoh 三状态（$M, I, D$）区分高开启与低延续罚分贴合成段生物空位；窄带 $|j - i| \le w$ 将复杂度从 $O(m^2)$ 压至 $O(w m)$。
- 同一反斜线 $i + j = k$ 无依赖契合 SIMD 与脉动阵列；Myers 64 位位并行与 WFA $O(n s)$ 按罚分推进进一步跳过大量精确单元。

## 带状 Gotoh 三状态仿射空位动态规划实现

::: {.并排 left=55%}
```python
    open_pen = gap_open + gap_extend
    for i in range(1, m + 1):
        j_lo, j_hi = max(1, i - band_width), min(n, i + band_width)
        for j in range(j_lo, j_hi + 1):
            cells_computed += 1
            sub = match_score if read[i - 1] == ref_slice[j - 1] else -mismatch_penalty
            i_mat[i][j] = max(m_mat[i - 1][j] - open_pen, i_mat[i - 1][j] - gap_extend)
            d_mat[i][j] = max(m_mat[i][j - 1] - open_pen, d_mat[i][j - 1] - gap_extend)
            m_mat[i][j] = max(m_mat[i - 1][j - 1] + sub, i_mat[i][j], d_mat[i][j])
```

- 仅在主对角线带宽 $2w + 1$ 内同步递推插入、缺失与综合匹配三状态，规避对角线外角无效填表。
- 内循环全为小整数加减与取最大值比较，算术强度极低，是脉动阵列与位并行卸载的黄金算子。
:::

## 读段堆叠变异检测与贝叶斯二倍体基因型推断
<!-- 大纲 变异检测、泛基因组与前沿专题 -->

![](fig/variant_calling_bayes.svg){width=54%}

- 融合 Phred 质量分数 $\epsilon_r = 10^{-Q_r / 10}$ 的贝叶斯模型稳健滤除低质量误读（$\Pr(\text{AA} \mid D) \approx 0.9992$），高置信识别真实杂合变异（$\text{QUAL} = 257.5$）。
- 面对串联重复区短插入缺失，工业界采用局部德布鲁因图单倍型重组装（GATK）或多通道堆叠张量卷积分类（DeepVariant）。

## 基于 Phred 质量分数的贝叶斯基因型似然实现

::: {.并排 left=55%}
```python
    for base, q in zip(bases, phred_scores):
        eps = 10.0 ** (-q / 10.0)
        p_rr = (1.0 - eps) if base == ref_base else (eps / 3.0)
        p_aa = (1.0 - eps) if base == alt_base else (eps / 3.0)
        if base == ref_base or base == alt_base:
            p_ra = 0.5 * (1.0 - eps) + 0.5 * (eps / 3.0)
        else:
            p_ra = eps / 3.0
        log_posts[ref_base + ref_base] += math.log(p_rr)
        log_posts[ref_base + alt_base] += math.log(p_ra)
        log_posts[alt_base + alt_base] += math.log(p_aa)
```

- 每条读段等概率采样自父母两条同源染色体，杂合条件似然为两条单倍体似然的算术平均。
- 对数域连加全部独立读段似然并融合群体先验，即可精确区分随机测序散粒噪声与真实二倍体基因型。
:::

## 泛基因组有向无环变异图与参考偏见消除

![](fig/pangenome_dag_vs_linear.svg){width=54%}

- 单一线性参考（如 GRCh38）仅保留单等位路径，携带 8 bp 人群多态插入的读段因重罚跌至 21 分而遭参考偏见丢弃。
- 泛基因组有向无环变异图将人群变异编码为并行分支，拓扑动态规划斩获满分 56 分，同时带来稀疏图间接指针追逐访存挑战。

## 泛基因组有向无环图拓扑动态规划实现

::: {.并排 left=55%}
```python
    for i in range(1, m + 1):
        r_ch = read[i - 1]
        for c in range(g_len):
            sub = match_score if r_ch == char_bases[c] else -mismatch_penalty
            best = -(i - 1) * indel_penalty + sub
            for p in char_preds[c]:
                best = max(best, dp[i - 1][p] + sub, dp[i][p] - indel_penalty)
            best = max(best, dp[i - 1][c] - indel_penalty)
            dp[i][c] = best
```

- 将线性比对的固定前一列 $j - 1$ 推广为遍历字符顶点 $c$ 的全体入边前驱集合 $\text{Pred}(c)$ 取极值。
- 图分叉与合流使前驱地址非连续，空间局部性与宽向量连续预取效率显著低于线性序列比对。
:::

## 基因组分析核心计算阶段与系统瓶颈总览

| 计算阶段或专题 | 核心算法与数据结构 | 时间或空间复杂度特征 | 微结构瓶颈与 9.2.4 加速落点 |
| --- | --- | --- | --- |
| 种子定位与宏基因组 | $(w, k)$-Minimizer、FM-Index、LCA 哈希 | 索引 2 至 8 GiB，查找 $O(\|P\|)$ | 大跨度伪随机访存穿透末级缓存 |
| 无错杀预比对过滤 | 鸽巢 $e + 1$ 分段、$q$-gram 与位掩码 | 线性扫描筛除逾 95% 假候选 | 百吉字节流契合近存储与位并行卸载 |
| 序列比对与波前扩展 | 带状 Gotoh、Myers 位向量、WFA 波前 | 单窗口压至 $O(w m)$ 或 $O(n s)$ | 低算术强度，反斜线契合脉动阵列 |
| 变异检测与泛基因组 | 贝叶斯似然、DeepVariant、DAG 拓扑比对 | 规则卷积或按入边度数拓扑递推 | 卷积适配张量核，图分叉引发指针追逐 |

明确各阶段算子递推与访存瓶颈后，第 9.2.4 节将深入位并行、脉动阵列、存储内过滤与纳米孔原始电流实时加速。
