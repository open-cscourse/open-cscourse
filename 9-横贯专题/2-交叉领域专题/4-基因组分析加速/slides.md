# 基因组分析加速

## 本节逻辑脉络与全书跨层协同收官定位

<!-- 大纲 序列比对加速 -->

![](fig/roadmap.svg){width=73%}

紧承第 9.2.3 节种子-过滤-扩展流水线，本节依次突破比对算力复杂度墙、存储总线搬运墙与物理传感器实时文本转换延迟墙。

## 平移汉明掩码与零假阴性位并行预比对过滤

![](fig/shd_bitfilter.svg){width=72%}

生成 $2e + 1$ 条平移异或掩码并用短零游程翻转消除随机单碱基巧合，在严格保持零假阴性的前提下于数纳秒内筛除逾九成五假候选。

## Myers 列差分机器字并行与反斜线波前脉动阵列

![](fig/myers_systolic.svg){width=72%}

通用处理器借相邻格差分三值性质单拍并行更新整列 64 格；专用硬件将零依赖反对角线映射为邻间直连脉动链，仅需 $m + n - 1$ 周期。

## 短零游程消除与 Myers 位向量动态规划核心实现

::: {.并排 left=50%}
```python
    full = (1 << width) - 1
    h = mask & full
    l1 = ((h << 1) | 1) & full
    r1 = (h >> 1) | (1 << (width - 1))
    z1 = l1 & (~h & full) & r1
    amended = h | z1
    if max_zero_run >= 2 and width >= 2:
        l2 = ((h << 2) | 3) & full
        r2 = (h >> 2) | (3 << max(0, width - 2))
        z2_low = l1 & (~h & full) & (~r1 & full) & r2
        z2_high = l2 & (~l1 & full) & (~h & full) & r1
        amended = amended | z2_low | z2_high
```

```python
    for ch in ref_slice:
        eq = peq.get(ch, 0)
        xv = eq | vn
        xh = (((eq & vp) + vp) ^ vp) | eq
        ph = vn | (~(xh | vp) & mask)
        mh = vp & xh
        if ph & msb:
            curr_dist += 1
        elif mh & msb:
            curr_dist -= 1
        ph = ((ph << 1) | 1) & mask
        mh = (mh << 1) & mask
        vp = mh | (~(xv | ph) & mask)
        vn = ph & xv
```
:::

左栏用纯机器字移位逻辑翻转孤立短零段；右栏借整数加法进位传播在单机器字内无损递推精确编辑距离。

## 近内存与固态盘存储内过滤破除数据搬运墙

<!-- 大纲 存储内基因组分析加速 -->

![](fig/ndp_genstore.svg){width=71%}

纯算力提速受阿姆达尔定律封顶；利用 HBM 逻辑层高并发栈内带宽与固态盘内部多通道闪存聚合带宽可从源头截断无效总线流量。

## 阿姆达尔纯算力封顶对比存储内协同加速核算

```python
    host_io_s = raw_reads_gib / io_pcie_bw_gibs
    base_total_s = host_io_s + host_seed_filter_s + host_dp_s
    dp_share = host_dp_s / base_total_s

    dp_only_s = host_io_s + host_seed_filter_s + (host_dp_s / dp_accel_factor)
    dp_only_speedup = base_total_s / dp_only_s
    amdahl_dp_limit = 1.0 / (1.0 - dp_share)

    surviving_gib = raw_reads_gib * (1.0 - isp_filtered_share)
    isp_scan_s = raw_reads_gib / nand_internal_bw_gibs
    host_surviving_io_s = surviving_gib / io_pcie_bw_gibs
    ndp_io_stage_s = max(isp_scan_s, host_surviving_io_s)
    ndp_seed_s = (host_seed_filter_s * (1.0 - isp_filtered_share)) / pim_seed_speedup
    ndp_dp_s = (host_dp_s * (1.0 - isp_filtered_share)) / dp_accel_factor
```

对 `300 GiB` 负载仅将动态规划提速百倍端到端仅快 $1.66$ 倍；固态盘内原位拦截八成五流量协同近内存与脉动阵列可提速 $14.35$ 倍并节电近九成。

## 纳米孔 ReadUntil 自适应采样与原始电流直接映射

<!-- 大纲 原始信号基因组分析 -->

![](fig/nanopore_rawhash.svg){width=72%}

跳过高延迟神经网络碱基识别文本层，直接对皮安级穿孔电流做分割、抗漂移归一化与量化哈希查表，驱动亚秒级单孔电压反转弹出宿主。

## 电流事件抗漂移量化与实时病原体富集核算实现

::: {.并排 left=50%}
```python
    mean_v = sum(events_pa) / len(events_pa)
    var_v = sum((x - mean_v) ** 2 for x in events_pa) / len(events_pa)
    std_v = math.sqrt(var_v) if var_v > 1e-12 else 1.0

    levels = (1 << quant_bits) - 1
    bins: list[int] = []
    for x in events_pa:
        z = (x - mean_v) / std_v
        z_clipped = min(clip_z, max(-clip_z, z))
        ratio = (z_clipped + clip_z) / (2.0 * clip_z)
        bins.append(int(round(ratio * levels)))
```

```python
    keep_prob = target_fraction * (1.0 - target_fnr) + (1.0 - target_fraction) * host_fpr
    reject_cycle_s = decision_latency_s + unblock_s + capture_gap_s
    mean_cycle_s = keep_prob * base_cycle_s + (1.0 - keep_prob) * reject_cycle_s
    ru_target_bps = (
        num_pores * (target_fraction * (1.0 - target_fnr) * molecule_len_bp) / mean_cycle_s
    )
    enrichment = ru_target_bps / base_target_bps
```
:::

左栏用滑窗统计归一化消除孔间偏移增益漂移并标量量化；右栏核算 `0.40 s` 弹出宿主带来 $11.78$ 倍病原体富集。

## 基因组跨层加速体系与全书系统设计思想总览

| 瓶颈所在层次 | 传统黑盒路径的核心代价 | 跨层软硬件协同破局机制 | 正确性与工程适用边界 |
|---|---|---|---|
| 预过滤与验证算力 | 九成五假候选耗尽 $O(m^2)$ 填表 | SHD 短零消除、Myers 位向量、反斜线脉动链 | 预过滤须严守零假阴性铁律 |
| 内存通道候选初筛 | 海量短串位表频繁挤占外部主存总线 | HBM 底层逻辑裸片原位扫描存在性位向量 | 严格受逻辑层面积与热预算约束 |
| 固态盘至主机总线 | 百吉字节读段跨 PCIe 搬入后即丢弃 | 固态盘内多通道闪存聚合带宽流式原位拦截 | 仅适用于极简顺序高淘汰率扫描 |
| 传感器至文本接口 | 神经网络碱基识别排队错失弹出窗口 | 原始电流抗漂移量化信号哈希驱动电压反转 | 离线预建孔道电流模型哈希索引 |

精准测量真实物理瓶颈，在严守正确性不变量的前提下勇敢打破僵化层间接口，正是贯穿全书九章的核心系统工程精神。
