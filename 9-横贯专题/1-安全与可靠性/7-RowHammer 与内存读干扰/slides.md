# RowHammer 与内存读干扰

## 跨层物理完整性攻击的定位与推进脉络

<!-- 大纲 读干扰物理成因与系统提权 -->

![](fig/roadmap.svg){width=61%}

无特权进程仅凭高频合法读取自身内存行，即可经字线耦合在相邻内核页表物理行翻转比特。本节依次剖析物理机理、微缩表征、新型干扰与可证明架构防护。

## 1T1C 子阵列双侧夹击与页表自映射提权

![](fig/subarray_pte.svg){width=66%}

执行 `clflush` 或冲突驱逐集绕过缓存并交替读取同存储体上下攻击行，叠加耦合加速受害电容失荷；配合页表项喷射敲翻 PFN 比特即可令用户虚拟页自映射页表本身。

## 多代 DRAM 临界阈值微缩趋势与单元极性规律

<!-- 大纲 微缩实测规律与新型读干扰 -->

![](fig/scaling_characterization.svg){width=70%}

单刷新窗口可容纳逾百三十万次行激活，而最小临界阈值已自十余万次跌至约 4800 次；折叠位线中的真单元与反相单元分别将失荷映射为 `1→0` 与 `0→1` 翻转。

## 新型读干扰现象（多行协同、Half-Double 与 RowPress）

![](fig/rowpress_halfdouble.svg){width=68%}

Half-Double 借距离 1 近邻行的偶发补刷将耦合接力放大至距离 2 远邻行；RowPress 拉长字线导通时间 $t_{\text{ON}}$ 诱发持续漏电，使翻位所需激活总次数锐减一至两个数量级。

## 融合开关次数与字线长开时长的读干扰物理模型

```python
def simulate_disturbance_flip(
    events: list[tuple[int, float]], n_rh: int = 10_000,
    t_ras_ns: float = 35.0, alpha_press: float = 0.08, relay_d2: float = 0.12, anti_cell: bool = False,
) -> dict[str, object]:
    """模拟单刷新窗口内受害单元在字线开关、RowPress 长开与距离 2 接力下的电荷流失与翻转。"""
    leak, has_d1 = 0.0, any(abs(d) == 1 for d, _ in events)
    for dist, t_on_ns in events:
        eff = 1.0 + alpha_press * max(0.0, (t_on_ns - t_ras_ns) / t_ras_ns)
        if abs(dist) == 1 or (abs(dist) == 2 and has_d1):
            leak += (eff if abs(dist) == 1 else relay_d2 * eff) / n_rh
    flipped, init_bit = leak >= 1.0, (0 if anti_cell else 1)
    return {"charge_margin": max(0.0, 1.0 - leak), "flipped": flipped,
            "bit": (init_bit, (1 - init_bit) if flipped else init_bit)}
```

将单次导通时长拉长至微秒级可令每次激活产生逾十倍等效电荷损耗，仅用不足千次激活即可越过万次基准阈值并规避纯激活计数防线。

## 商业缓解攻防教训与四类可证明架构级防护

<!-- 大纲 商业缓解复盘与架构级防护 -->

![](fig/defenses_arch.svg){width=67%}

倍增刷新开销沉重，常规 ECC 易遭三位伴随式碰撞静默篡改，芯片内黑盒定长表 TRR 则被多行诱饵挤出击穿；架构级防护须依托开放设计提供严格安全上界。

## 无状态概率相邻行激活 PARA 的可靠性与带宽开销核算

```python
def para_required_prob(
    n_rh: int,
    target_fail_prob: float = 1e-15,
    years: float = 5.0,
    t_refw_ms: float = 64.0,
    blast_neighbors: int = 2,
) -> dict[str, float]:
    """计算无状态概率防护 PARA 达到给定年限可靠性指标所需的补刷概率 p 与额外激活占比。"""
    total_windows = (years * 365.25 * 86400.0 * 1000.0) / t_refw_ms
    per_win_budget = target_fail_prob / total_windows
    p = 1.0 - math.exp(math.log(per_win_budget) / n_rh)
    return {"prob_p": p, "extra_act_ratio": blast_neighbors * p}
```

PARA 以零片上状态彻底免疫表挤出，但在 $N_{\text{RH}} = 4800$ 且覆盖 4 条邻行时，维持五年 $10^{-15}$ 失效率需付出约 $4.65\%$ 的附加行激活带宽开销。

## Graphene 基于频繁项溢出上界的确定性零漏报算法

```python
def graphene_misra_gries_guard(seq: list[int], t: int, w_max: int) -> dict[str, int]:
    """基于 Misra-Gries 频繁项与溢出保底计数器实现窗口内零漏报确定性预防补刷。"""
    slots, table, gap, spill, peak, refs = max(1, w_max // t), {}, {}, 0, 0, 0
    for row in seq[:w_max]:
        gap[row] = gap.get(row, 0) + 1
        evict = next((r for r, c in table.items() if c == spill), None)
        if row in table: table[row] += 1
        elif len(table) < slots or evict is not None:
            if len(table) >= slots and evict is not None: del table[evict]
            table[row] = spill + 1
        else: spill += 1
        if table.get(row, -1) > 0 and table[row] % t == 0: refs, gap[row] = refs + 1, 0
        peak = max(peak, gap[row])
    return {"num_slots": slots, "spill": spill, "refreshes": refs, "max_gap": peak}
```

配置 $k = \lfloor W_{\text{max}} / T \rfloor$ 个槽位严格保证全窗口 $\text{spill} < T$，达标行每跨越 $T$ 的整数倍补刷且不归零，以约 $41\text{ KiB}$ 存储实现零漏报（较全行表压缩近 75 倍）。

## BlockHammer 融合字线导通时长的主动调度节流

```python
def blockhammer_time_throttle(
    events: list[tuple[int, float]],
    throttle_limit: float,
    t_ras_ns: float = 35.0,
    alpha_press: float = 0.08,
) -> set[int]:
    """将行激活次数与长开导通时长折算为等效干扰负载，识别需在调度层主动节流的高危行。"""
    loads: dict[int, float] = {}
    for row, t_on_ns in events:
        extra_on = max(0.0, (t_on_ns - t_ras_ns) / t_ras_ns)
        loads[row] = loads.get(row, 0.0) + (1.0 + alpha_press * extra_on)
    return {r for r, load in loads.items() if load >= throttle_limit}
```

将激活次数与超额导通时长统一折算进双计数布隆过滤器并在调度层主动延迟高危行，无需获知芯片内部物理相邻拓扑即可同步阻断高频敲击与长开攻击。
