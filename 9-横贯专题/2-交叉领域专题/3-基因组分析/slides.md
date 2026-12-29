# 基因组分析

## 本节逻辑脉络与跨层定位

<!-- 大纲 基因组测序与分析流程 -->

![](fig/roadmap.svg){width=73%}

将三十亿碱基基因组重建转化为高噪声短串近似匹配任务，依次剖析测序数据流瓶颈、三阶段映射算法与泛基因组图演进。

## 碎片化高通量测序权衡与二级分析流水线瓶颈

![](fig/sequencing_pipeline.svg){width=70%}

二代短读长误码率低但难消歧长重复区，三代长读长跨越重复区但富含插入缺失；碱基识别与读段映射占二级流水线总耗时六成五至八成。

## 读段映射的种子-过滤-扩展三阶段流水线

<!-- 大纲 读段映射与序列比对 -->

![](fig/seed_filter_extend.svg){width=72%}

微秒级压缩索引查表配合鸽巢原理零假阴性预过滤筛除逾九成五假候选，使单样本带状动态规划总计算量相对暴力填表锐减逾千万倍。

## FM-Index 反向精确查找与带状仿射动态规划波前

![](fig/fm_banded_dp.svg){width=71%}

FM-Index 在与参考总长无关的 $O(|P|)$ 步内收缩后缀区间；带状 Gotoh 算法将复杂度压至 $O(w m)$ 并暴露无依赖的反斜线并行波前。

## FM-Index 反向查找与鸽巢分段零漏报过滤实现

::: {.并排 left=50%}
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

```python
    candidates: set[int] = set()
    for p in range(parts):
        seg_start = (p * m) // parts
        seg_end = ((p + 1) * m) // parts
        segment = read[seg_start:seg_end]
        for hit_pos in fm_backward_search(index, segment):
            cand_start = hit_pos - seg_start
            if -max_edits <= cand_start <= len(reference) - m + max_edits:
                candidates.add(max(0, cand_start))
```
:::

左栏利用累积频次表与前缀秩表反向收缩区间；右栏将读段均分为 $e + 1$ 段召回精确种子，严格保证编辑距离阈值内零假阴性。

## 带状 Gotoh 三状态仿射空位动态规划实现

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

仅在主对角线窄带 $|j - i| \le w$ 内同步递推插入、缺失与综合匹配三状态，兼顾生物学成段空位偏好与线性时间复杂度。

## 读段堆叠变异检测与泛基因组变异图无偏比对

<!-- 大纲 基因组分析专题 -->

![](fig/variant_pangenome.svg){width=71%}

贝叶斯质量加权与深度卷积张量精准剥离测序噪声；泛基因组有向无环变异图消除单一线性参考偏见，同时引入稀疏图随机访存挑战。

## 贝叶斯基因型似然与泛基因组拓扑动态规划实现

::: {.并排 left=50%}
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
```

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
:::

左栏按 Phred 分数加权累积二倍体对数似然；右栏沿有向无环图全部入边前驱递推，挽救因多态插入被线性参考拒绝的变异读段。

## 基因组分析核心计算阶段与系统瓶颈特征总览

| 计算阶段或专题 | 核心算法与数据结构 | 时间或空间复杂度特征 | 微结构瓶颈与 9.2.4 加速落点 |
|---|---|---|---|
| 种子定位与宏基因组 | `(w, k)`-Minimizer 哈希表、FM-Index | 索引 `2-8 GiB`，查找 $O(|P|)$ | 大跨度伪随机访存触发末级缓存缺失 |
| 无错杀预比对过滤 | 鸽巢原理 $e + 1$ 分段、$q$-gram 计数 | 线性扫描筛除逾 `95%` 假候选 | 百吉字节数据流契合近存储与位并行卸载 |
| 序列比对与局部扩展 | 带状 Gotoh 三状态仿射空位动态规划 | 单窗口由 $O(m^2)$ 压至 $O(w m)$ | 低算术强度，反斜线波前契合脉动阵列 |
| 变异检测与泛基因组 | 贝叶斯似然、DeepVariant、DAG 图比对 | 多通道卷积或按入边度数拓扑递推 | 卷积契合张量核，图分叉引发指针追逐 |

明确各阶段算子递推结构与访存瓶颈后，第 9.2.4 节将深入位并行、脉动阵列、存储内过滤与纳米孔原始信号实时加速。
