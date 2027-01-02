# 可靠性与容错

## 故障传播链与硬件生命周期浴盆曲线
<!-- 大纲 可靠性度量与高可用缩放 -->

![](fig/fault_chain_bathtub.svg){width=54%}

潜伏故障经路径激活变为内部错误，越过服务边界才演变为外部失效；偶然随机期内瞬时失效率近似恒定，可靠度服从指数衰减 $R(t) = e^{-\lambda t}$。

## 串联集群故障放大与 MTTR 高可用杠杆

![](fig/series_parallel_fleet.svg){width=54%}

万卡紧耦合同步属于串联系统，集群 MTTF 线性坍塌至小时级；相比硬件翻倍延寿，通过自动热备切换将 MTTR 缩短十倍是达成五个九的核心杠杆。

## 可靠性、串联缩放与并联可用性核算

::: {.并排 left=56%}
```python
def reliability_metrics(
    unit_mttf_h: float, mttr_h: float, series_nodes: int = 1, parallel_k: int = 1
) -> dict[str, float]:
    """核算单节点 FIT 失效率、稳态可用性、串联集群 MTTF 与独立并联系统可用性。"""
    fit = 1e9 / unit_mttf_h
    unit_avail = unit_mttf_h / (unit_mttf_h + mttr_h)
    series_mttf_h = unit_mttf_h / series_nodes
    parallel_avail = 1.0 - pow(1.0 - unit_avail, parallel_k)
    downtime_min_yr = (1.0 - unit_avail) * 8760.0 * 60.0
    return {
        "fit": fit,
        "unit_avail": unit_avail,
        "downtime_min_yr": downtime_min_yr,
        "series_mttf_h": series_mttf_h,
        "parallel_avail": parallel_avail,
    }
```

- 单卡 MTTF 为 50,000 小时对应 20,000 FIT，一万卡串联集群无故障间隔骤降至 5 小时。
- MTTR 从 5 小时压缩至 0.5 小时，年停机由 52.55 分钟降至 5.26 分钟，一步达标五个九。
- 跨供电与网络故障域隔离消除共模单点，方能兑现并联可用性 $1 - (1 - A)^k$。
:::

## (72, 64) 扩展汉明单纠双检与 Chipkill 容错
<!-- 大纲 检错纠错码与分布式纠删码 -->

![](fig/secded_chipkill.svg){width=54%}

最小汉明距离 $d_{\min} = 4$ 支撑单比特自纠与双比特停机；Chipkill 将编码粒度升至多比特有限域符号并跨多颗 DRAM 颗粒交错，抵御整颗内存芯片物理烧毁。

## (72, 64) 单纠双检伴随式解码实现

::: {.并排 left=56%}
```python
def secded72_decode(cw: int) -> tuple[str, int | None]:
    """伴随式解码 (72, 64) 码字，区分零错直通、单比特自动纠正与双比特不可纠报错。"""
    syn = 0
    for pos in range(1, 72):
        if (cw >> pos) & 1:
            syn ^= pos
    odd = cw.bit_count() & 1
    if (syn != 0 and odd == 0) or syn >= 72:
        return ("ded_uncorrectable", None)
    cw ^= (1 << syn) if odd == 1 else 0
    val = sum(((cw >> pos) & 1) << idx for idx, pos in enumerate(DATA_POS_72))
    return ("sec_corrected" if odd == 1 else "ok", val)
```

- 仅凭 12.5% 位宽开销，利用 7 位伴随式 `syn` 结合全局奇偶 `odd` 在单周期完成三态判定。
- 全部 72 种单比特翻转均由 `cw ^= (1 << syn)` 精确复原，全部 2556 种双比特错零误纠拦截。
:::

## (10, 4) 里德-所罗门纠删码与三副本权衡

![](fig/rs_erasure_raid.svg){width=54%}

掉盘下标已知即构成擦除，只需 $d_{\min} \ge m + 1$ 即可恢复任意 $m$ 盘丢失；100 PB 对象池采用 (10, 4) 纠删码仅需 140 PB 裸盘，以 10 倍修复读流量换取 160 PB 空间节省。

## 素域柯西矩阵纠删码重构实现

::: {.并排 left=58%}
```python
def rs_erasure_reconstruct(
    surviving: dict[int, list[int]], k_data: int, m_parity: int
) -> list[bytes]:
    """任取 k 个存活分片，在 F_257 上通过高斯消元精确恢复全部 k 个原始数据分片。"""
    gen = _cauchy_generator(k_data, m_parity)
    aug = [gen[i][:] + surviving[i][:] for i in sorted(surviving)[:k_data]]
    for piv in range(k_data):
        swap = next(r for r in range(piv, k_data) if aug[r][piv] != 0)
        aug[piv], aug[swap] = aug[swap], aug[piv]
        inv = pow(aug[piv][piv], -1, GF_PRIME)
        aug[piv] = [(v * inv) % GF_PRIME for v in aug[piv]]
        for r in (r for r in range(k_data) if r != piv and aug[r][piv]):
            aug[r] = [(a - aug[r][piv] * b) % GF_PRIME for a, b in zip(aug[r], aug[piv])]
    return [bytes(aug[j][k_data:]) for j in range(k_data)]
```

- 满足最大距离可分（MDS）的柯西矩阵保证任意 $k \times k$ 存活子方阵必然满秩可逆。
- (10, 4) 方案全部 1001 种四盘同时损毁组合均可借高斯消元逐字节精确还原。
:::

## 静默数据损坏穿透盲区与模 15 残数拦截
<!-- 大纲 静默数据损坏与检查点定律 -->

![](fig/sdc_alu_residue.svg){width=54%}

操作数剥离 ECC 进入无校验乘加器后，老化异常核偶发算错会被写回端重新赋予合法校验码酿成静默数据损坏；模 15 算术残数旁路与集群黄金巡检构成纵深反制。

## 模 15 算术残数旁路并行核验实现

::: {.并排 left=56%}
```python
def alu_residue_mul_add(
    a: int, b: int, c: int, mod_base: int = 15, injected_delta: int = 0
) -> tuple[bool, int]:
    """用模 15 残数不变量并行核验乘加器 a * b + c，拦截无 ECC 通路上的静默算术错误。"""
    raw_out = (a * b + c) + injected_delta
    expected_res = (((a % mod_base) * (b % mod_base)) + (c % mod_base)) % mod_base
    return ((raw_out % mod_base) == expected_res, raw_out)
```

- 依据模剩余类环同态性，64 位整数按 4 位切分经循环进位折叠即可无除法算出模 15 残数。
- 任意 $\pm 2^k \bmod 15$ 恒落于 $\{1, 2, 4, 8\}$ 而永不为 0，100% 捕获全部 128 种单比特算错。
- 叠加 ABFT 矩阵校验和与空闲黄金已知答案巡检，自动隔离老化异常核。
:::

## 大规模训练检查点与 Young-Daly 最优间隔

![](fig/checkpoint_young_daly.svg){width=54%}

检查点周期 $\tau$ 平衡主动写阻塞 $C_{\text{ckpt}} / \tau$ 与故障半周期白跑 $\tau / (2 M)$；万卡集群用异步内存快照将写阻塞由 120 s 压至 3 s，有效算力比由 88.5% 跃升至 98.2%。

## Young-Daly 最优检查点周期与有效算力核算

::: {.并排 left=56%}
```python
def young_daly_checkpoint(
    ckpt_cost_s: float, cluster_mttf_s: float, interval_s: float | None = None
) -> dict[str, float]:
    """求解 Young-Daly 最优检查点间隔并核算指定周期下的开销占比与有效算力比。"""
    opt_s = (2.0 * ckpt_cost_s * cluster_mttf_s) ** 0.5
    tau = opt_s if interval_s is None else interval_s
    waste = (ckpt_cost_s / tau) + (tau / (2.0 * cluster_mttf_s))
    return {"opt_interval_s": opt_s, "waste_ratio": waste, "goodput": max(0.0, 1.0 - waste)}
```

- 在最优点 $\tau_{\text{opt}} = \sqrt{2 C_{\text{ckpt}} M}$ 处，主动保存损耗与故障回滚损耗严格相等。
- 万卡集群（$M = 5\text{ h}$）下，异步内存快照较同步落盘净赢回近千张 GPU 等效产出。
- 面对确定性玻尔软件缺陷，同源多副本无效，须依托形式化验证根除逻辑漏洞。
:::

## 车规错拍双核锁步与航天三模冗余架构
<!-- 大纲 车规航天芯片与云原生韧性 -->

![](fig/dcls_tmr_hardware.svg){width=54%}

车规 ASIL-D 芯片借 2 拍错拍双核锁步（DCLS）躲避同拍电压毛刺并切入安全态；航天抗辐射芯片借三模冗余（TMR）三取二多数表决实时掩蔽单路故障。

## 三模可靠度翻转边界与云原生韧性准则

::: {.并排 left=54%}
```python
def tmr_reliability(r_module: float, r_voter: float = 1.0) -> float:
    """核算三模冗余（TMR）串联表决器后的系统可靠度 R_v * (3 R^2 - 2 R^3)。"""
    return r_voter * (3.0 * r_module * r_module - 2.0 * pow(r_module, 3))
```

- 三模冗余仅在单模块可靠度 $R > 0.5$ 时优于单模块（0.99 升至 0.9997，0.40 反降至 0.352），且受串联表决器可靠度 $R_v$ 封顶。
- 内存后台巡检擦洗及时清除潜伏单比特软错误，避免累积演化为不可纠双错。
- 云服务借单元化爆炸半径隔离、优雅降级、背压熔断加抖动退避及生产混沌工程闭合韧性防线。
:::
