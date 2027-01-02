# 基因组分析加速

## 端到端三大瓶颈墙与跨层加速器谱系
<!-- 大纲 瓶颈转移与位并行预过滤 -->

![](fig/data_movement_taxonomy.svg){width=54%}

基因组读段映射计算强度极低；随着硬件加速推进，主导瓶颈依次由算力复杂度墙迁移至存储数据搬运墙与传感器文本转换延迟墙。

## 平移汉明距离零假阴性预比对过滤

![](fig/shd_bitfilter.svg){width=54%}

生成 $2e + 1$ 条平移异或掩码并翻转孤立短零段消除四字母随机巧合，严守零假阴性铁律的同时在数纳秒内筛除逾九成八假阳性候选。

## 短零游程消除与平移过滤核心实现

::: {.并排 left=56%}
```python
def amend_short_zero_runs(mask: int, width: int, max_zero_run: int = 2) -> int:
    """用纯字长位运算将长度不超过 max_zero_run 的孤立短零段翻转为 1，保留长匹配零段。"""
    if width <= 0 or max_zero_run <= 0:
        return mask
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
    return amended & full
```

- 纯机器字移位与按位逻辑翻转 101 与 1001 孤立伪零
- 鸽巢原理保证总失配位不超过 $e(1 + s_{\max})$，零漏报
- 硬件演进至 FPGA 邻域查找表（GateKeeper）与迷宫路由（SneakySnake）
:::

## Myers 机器字位向量编辑距离与进位链并行
<!-- 大纲 位向量比对与脉动阵列 -->

![](fig/myers_bitvector.svg){width=54%}

利用相邻单元格垂直差值仅取 $\{-1, 0, +1\}$ 的性质将整列 64 格压缩入两枚寄存器，借硬件整数加法进位链单拍完成无分支列并行更新。

## Myers 列差分位向量动态规划主循环

::: {.并排 left=56%}
```python
    vp = mask
    vn = 0
    curr_dist = m
    msb = 1 << (m - 1)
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

- 每读入一列参考字符仅需约 12 条基本整数指令更新 64 格
- 复杂度降至 $O(n \lceil m / w \rceil)$，与二维动态规划严格等价
- 仿射空位场景进一步演化为条带化 SIMD 与 $O(s \cdot e)$ 波前算法 WFA
:::

## 反斜线波前脉动阵列与专用比对硬件

![](fig/systolic_wavefront.svg){width=54%}

反对角线 $i + j = k$ 零依赖特性自然映射为邻间直连一维脉动阵列，仅需 $m + n - 1$ 周期；Darwin、GenAx 与 GenASM 进一步攻克回溯存储与进位链功耗。

## 近内存 HBM 逻辑层与 DRAM 子阵列原位初筛
<!-- 大纲 近内存与存储内原位过滤 -->

![](fig/pim_dram_subarray.svg){width=54%}

利用三维堆叠 HBM 硅通孔栈内高带宽在底层逻辑裸片原位累加短串位向量（GRIM-Filter），或借 DRAM 子阵列位线电荷共享完成超宽按位预过滤。

## NVMe 固态盘存储内原位过滤截断搬运墙

![](fig/isp_genstore.svg){width=54%}

GenStore 依托固态盘多通道 NAND 闪存聚合带宽（24 GiB/s）原位解决精确匹配并淘汰离群读段，削减 85% 总线流量，突破纯算力加速的阿姆达尔封顶。

## 阿姆达尔纯算力封顶与存储内协同核算

::: {.并排 left=56%}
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
    ndp_total_s = ndp_io_stage_s + ndp_seed_s + ndp_dp_s
```

- 300 GiB 负载仅把动态规划加速百倍，端到端仅快 1.66 倍
- 盘内拦截 85% 流量协同近内存与脉动阵列，端到端提速 14.35 倍
- 整机总能耗由 72.8 kJ 骤降至 8.23 kJ（8.85 倍能效跃升）
:::

## 纳米孔原始电流哈希映射与自适应采样闭环
<!-- 大纲 纳米孔原始信号实时映射 -->

![](fig/nanopore_rawhash.svg){width=54%}

跳过高排队延迟的深度神经网络碱基识别文本层，RawHash 对穿孔前缀电流做分割、抗漂移统计归一化与 4 比特量化哈希查表，0.40 s 反转电压弹出宿主。

## 抗漂移量化与实时病原体富集核算

::: {.并排 left=56%}
```python
    keep_prob = target_fraction * (1.0 - target_fnr) + (1.0 - target_fraction) * host_fpr
    reject_cycle_s = decision_latency_s + unblock_s + capture_gap_s
    mean_cycle_s = keep_prob * base_cycle_s + (1.0 - keep_prob) * reject_cycle_s
    ru_target_bps = (
        num_pores * (target_fraction * (1.0 - target_fnr) * molecule_len_bp) / mean_cycle_s
    )
    enrichment = ru_target_bps / base_target_bps
```

- 滑窗标准分数 $z_t = (e_t - \mu) / \sigma$ 严格约消孔间偏移与增益漂移
- 512 通道芯片 1% 临床脓毒症病原体，4.50 s 慢路径仅富集 3.48 倍
- RawHash 0.40 s（前 180 bp）弹出宿主，实现 11.78 倍物理实时富集
:::

## 基因组跨层加速体系与全书系统设计收官

| 瓶颈所在层次 | 传统路径的核心代价 | 跨层软硬件协同破局机制 | 正确性与工程适用边界 |
| --- | --- | --- | --- |
| 预过滤与验证算力 | 逾 95% 假候选耗尽 $O(m \cdot n)$ 填表 | SHD 短零消除、Myers 位向量、脉动阵列 | 预过滤严守零假阴性铁律 |
| 内存通道候选初筛 | 短串位表频繁挤占外部主存带宽 | HBM 逻辑裸片与 DRAM 子阵列原位扫描 | 严受逻辑层面积与散热刷新约束 |
| 固态盘至主机总线 | 数百 GiB 读段跨 PCIe 搬入后丢弃 | GenStore 盘内多通道闪存流式原位拦截 | 仅适于极简顺序高淘汰率扫描 |
| 传感器至文本接口 | 神经碱基识别排队错失弹出窗口 | RawHash 抗漂移量化信号哈希反驱电压 | 需离线预建孔道电流模型哈希表 |

严守正确性不变量，以实测穿透层间黑盒并兼顾能耗面积账本，是贯穿全书九章的跨层系统工程精神。
