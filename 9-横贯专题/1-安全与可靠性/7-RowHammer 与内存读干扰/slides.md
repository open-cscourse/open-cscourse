# RowHammer 与内存读干扰

## 1T1C 子阵列跨行字线耦合与电容失荷
<!-- 大纲 物理成因与跨代微缩 -->

![](fig/dram_disturbance_physics.svg){width=54%}

高频 `ACT` 与 `PRE` 电压跳变经字线寄生电容耦合、桥接漏电与衬底载流子注入加速相邻受害行电容失荷，在周期刷新 $t_{\text{REFW}}$ 前累计越过临界阈值 $N_{\text{RH}}$ 即发生位翻转。

## 缓存绕过、双侧夹击与真反相单元极性

![](fig/hammer_patterns_blast.svg){width=54%}

攻击程序须以 `clflush` 或冲突驱逐集绕过片上缓存，并在同存储体交替访存制造行缓冲器冲突；双侧夹击叠加两侧耦合，真单元与反相单元将单向失荷分别映射为 1 变 0 与 0 变 1。

## 跨代临界阈值微缩与单窗口激活余量

![](fig/scaling_budget_gap.svg){width=54%}

DDR4 单刷新窗口可容纳逾 132 万次有效行激活，而最小临界阈值 $N_{\text{RH}}$ 已自 DDR3 的 139,000 次跌至先进节点约 4,800 次，留给主动对手高达 276 倍的充裕敲击余量。

## 新型读干扰：RowPress 长开与 Half-Double 接力
<!-- 大纲 新型干扰与系统提权 -->

![](fig/rowpress_halfdouble.svg){width=54%}

RowPress 借开放页连续列读将字线导通时长 $t_{\text{ON}}$ 拉长至微秒级，使翻位所需 `ACT` 次数锐减一至两个数量级；Half-Double 则借距离 1 近邻补刷充当放大器，跨行翻转距离 2 远邻行。

## 融合开关与导通时长的读干扰模型

::: {.并排 left=58%}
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

将每次导通拉长至 4,235 ns 时单次等效电荷流失跃升至 10.6 倍，仅需 960 次激活即突破万次基准阈值，悄然绕过仅统计 `ACT` 次数的传统计数防线。
:::

## 页表项喷射自映射提权与 ECCploit 绕过

![](fig/pte_spray_ecc_bypass.svg){width=54%}

页表项喷射将内核页表诱导落入受害页框并敲翻 PFN 比特，令用户虚拟页自映射活跃页表；ECCploit 借纠错延迟侧信道定位多脆弱字，利用三位伴随式碰撞实现静默篡改。

## 芯片内黑盒 TRR 与 TRRespass 多行绕过
<!-- 大纲 工业缓解与架构级防护 -->

![](fig/trr_vs_trrespass.svg){width=54%}

芯片内黑盒 TRR 违背开放设计原则，受限于外围面积仅设十余个追踪槽位；TRRespass 用 18 条诱饵行反复冲刷定长表并抹除真实攻击行计数，使受害行在漏刷下翻位。

## 开放设计架构级防护范式与设计权衡

![](fig/arch_defenses_compare.svg){width=54%}

可证明架构防线涵盖零状态概率补刷 PARA、紧凑流计数 Graphene、DRAM 承载混合追踪 Hydra 与 DDR5 RFM/PRAC 标准，以及免拓扑依赖的主动节流 BlockHammer 与随机行交换 RRS。

## 无状态概率防护 PARA 的带宽开销核算

::: {.并排 left=58%}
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

PARA 零片上状态且免疫表挤出，但在 $N_{\text{RH}} = 4800$ 且覆盖 4 条邻行时，满足五年 $10^{-15}$ 失效率需付出约 4.65% 的附加行激活开销。
:::

## Graphene 基于溢出上界的零漏报流计数

::: {.并排 left=58%}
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

配置 $k = \lfloor W_{\max}/T \rfloor$ 槽位确保全窗口 $\text{spill} < T$，达标行每跨 $T$ 的整数倍补刷且不归零，单秩 16 存储体仅需约 41 KiB SRAM（较全行表压缩近 75 倍）。
:::

## BlockHammer 融合导通时长的主动节流

::: {.并排 left=58%}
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

双计数布隆过滤器在调度层主动延迟高危行激活，将超额字线导通时长一并折算为等效负载，无需获知内部物理相邻拓扑即可同步阻断高频敲击与 RowPress 长开攻击。
:::
