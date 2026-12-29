# 可靠性与容错

## 随机物理故障视角下的跨尺度可靠性脉络

<!-- 大纲 可靠性标尺与存储纠错编码 -->

![](fig/roadmap.svg){width=72%}

随机物理故障服从概率分布且不专挑系统薄弱口。本节贯通故障度量标尺、检错纠错编码、静默数据损坏猎杀、检查点回滚定律与车规航天及云原生容错设计。

## 故障传播链、浴盆曲线与高可用 MTTR 杠杆

![](fig/fault_bathtub_cluster.svg){width=73%}

潜伏故障被激活为内部错误，越过边界演变为失效；万卡同步串联使集群 MTTF 坍塌至小时级，而自动化秒级接管将 MTTR 缩短十倍是达成五个九高可用的核心杠杆。

## 单纠双检（SEC-DED）、Chipkill 与纠删码

![](fig/ecc_erasure_coding.svg){width=73%}

最小汉明距离 $d_{\min} = 4$ 支撑单错自纠与双错停机；Chipkill 跨多颗 DRAM 颗粒交错符号抵御整芯损毁，`(10, 4)` 纠删码以 1.4 倍空间容忍任意四盘同时掉线。

## (72, 64) 扩展汉明单纠双检伴随式解码实现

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

7 位伴随式结合全局奇偶位以 `12.5%` 空间开销精确复原全部 72 种单比特翻转，并100%拦截全部 2556 种双比特错误而零误纠。

## 素域柯西矩阵里德-所罗门纠删码恢复实现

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

掉盘位置已知即构成擦除；系统型柯西矩阵的任意 $k \times k$ 存活子方阵均满秩可逆，借高斯消元即可无损重建全部原始分片。

## 静默数据损坏穿透盲区与锁步及三模冗余

<!-- 大纲 静默数据损坏与高可靠硬件架构 -->

![](fig/sdc_lockstep_tmr.svg){width=73%}

无奇偶通路的乘加器发生老化算错后会被写回端赋予合法新 ECC 酿成静默数据损坏；车规芯片借错拍双核锁步躲避同拍毛刺，航天芯片借三模多数表决实时掩蔽单错。

## 算术残数校验与三模冗余可靠度翻转边界

$$R_{\text{TMR}} = R_v \bigl(3 R^2 - 2 R^3\bigr), \qquad (a \cdot b + c) \bmod 15 \equiv \bigl((a \bmod 15)(b \bmod 15) + c\bigr) \bmod 15$$

```python
def alu_residue_mul_add(
    a: int, b: int, c: int, mod_base: int = 15, injected_delta: int = 0
) -> tuple[bool, int]:
    """用模 15 残数不变量并行核验乘加器 a * b + c，拦截无 ECC 通路上的静默算术错误。"""
    raw_out = (a * b + c) + injected_delta
    expected_res = (((a % mod_base) * (b % mod_base)) + (c % mod_base)) % mod_base
    return ((raw_out % mod_base) == expected_res, raw_out)


def tmr_reliability(r_module: float, r_voter: float = 1.0) -> float:
    """核算三模冗余（TMR）串联表决器后的系统可靠度 R_v * (3 R^2 - 2 R^3)。"""
    return r_voter * (3.0 * r_module * r_module - 2.0 * pow(r_module, 3))
```

模 15 残数旁路捕获一切 $\pm 2^k$ 单比特算术错；三模冗余仅当单模块可靠度 $R > 0.5$ 时优于单模块，且受串联表决器可靠度 $R_v$ 封顶。

## 检查点回滚机制、内存擦洗与混沌工程

<!-- 大纲 检查点回滚定律与云原生韧性工程 -->

![](fig/checkpoint_young_daly.svg){width=74%}

同源多副本无法防御确定性软件缺陷；万卡训练借检查点回滚抵御单卡中断，配合后台巡检擦洗清除潜伏单错，并在生产云服务中靠故障域隔离、限流降级与混沌演练防雪崩。

## Young-Daly 最优检查点间隔与有效算力核算

$$\tau_{\text{opt}} = \sqrt{2 \cdot C_{\text{ckpt}} \cdot M}, \qquad W(\tau) = \frac{C_{\text{ckpt}}}{\tau} + \frac{\tau}{2 M}$$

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

在一万卡集群（$M = 5\text{ h}$）上，将同步落盘阻塞 $120\text{ s}$ 升级为异步主机内存快照 $3\text{ s}$，最优周期从 $34.6\text{ min}$ 加密至 $5.5\text{ min}$，有效算力比由 $88.5\%$ 跃升至 $98.2\%$。
