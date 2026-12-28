# 模型评测

## 本节逻辑脉络与出口标尺定位

<!-- 大纲 大模型基准评测 -->

![](fig/roadmap.svg){width=58%}

在两个入口与一个出口的系统闭环中，本节依次剖析客观抗污染基准与统计显著性检验、开放生成竞技场与自动裁判去偏、以及生产灰度监控飞轮。

## 跨分词器每字节比特数 BPB 与无偏 pass@k 估计

::: {.并排 left=52%}
```python
    nll_per_token = total_nll_nats / num_tokens
    ppl = math.exp(nll_per_token)
    bpb = total_nll_nats / (num_utf8_bytes * math.log(2.0))
    return {
        "nll_per_token": nll_per_token,
        "ppl": ppl,
        "bytes_per_token": num_utf8_bytes / num_tokens,
        "bpb": bpb,
    }
```

```python
def estimate_pass_at_k(n: int, c: int, k: int) -> float:
    """基于单题 n 次独立采样命中 c 次正确解，计算 pass@k 的无偏组合估计值。"""
    if n < k or k <= 0 or c < 0 or c > n:
        raise ValueError("参数必须满足 n >= k >= 1 且 0 <= c <= n")
    if n - c < k:
        return 1.0
    prod = 1.0
    for i in range(n - c + 1, n + 1):
        prod *= 1.0 - (k / i)
    return 1.0 - prod
```
:::

`BPB` 以原始 UTF-8 字节数为分母消除不同词表压缩率假象；超几何无偏 `pass@k` 消除经验通过率直接代入的有限样本向下偏差。

## 评测任务谱系与配对检验方差削减机理

![](fig/eval_spectrum_stats.svg){width=55%}

评测任务由封闭似然匹配向隔离沙箱单测及双盲成对比较演进；逐题配对检验剥离同对同错共性题目噪声，将比较标准误压缩数倍。

## 配对麦克尼马尔检验与题目簇级自助法实现

::: {.并排 left=51%}
```python
    n01 = sum(1 for a, b in zip(outcomes_a, outcomes_b) if a == 0 and b == 1)
    n10 = sum(1 for a, b in zip(outcomes_a, outcomes_b) if a == 1 and b == 0)

    se_ind = math.sqrt(acc_a * (1.0 - acc_a) / n + acc_b * (1.0 - acc_b) / n)
    se_paired = math.sqrt(max(0.0, n01 + n10 - ((n01 - n10) ** 2) / n)) / n

    discordant = n01 + n10
    if discordant == 0:
        chi2 = 0.0
        p_value = 1.0
    else:
        chi2 = (max(0.0, abs(n01 - n10) - 1.0) ** 2) / discordant
        p_value = math.erfc(math.sqrt(chi2 / 2.0))
```

```python
    rng = random.Random(seed)
    q_means = [sum(r) / len(r) for r in question_rollouts]
    num_q = len(q_means)
    point_mean = sum(q_means) / num_q

    boot_means: list[float] = []
    for _ in range(num_boot):
        sample_sum = sum(q_means[rng.randrange(num_q)] for _ in range(num_q))
        boot_means.append(sample_sum / num_q)
    boot_means.sort()
```
:::

配对麦克尼马尔检验聚焦分歧题 $(n_{01}, n_{10})$ 判定改进显著性；多采样评测须在单题簇层级有放回自助重采样以囊括簇内正相关性。

## 双盲竞技场布拉德利-特里极大似然等级分求解

<!-- 大纲 开放式生成与自动裁判 -->

```python
        for ma, mb, score_a in matches:
            ia, ib = idx[ma], idx[mb]
            p_ab = _sigmoid(beta[ia] - beta[ib])
            w = max(p_ab * (1.0 - p_ab), 1e-9)
            diff = score_a - p_ab
            grad[ia] += diff
            grad[ib] -= diff
            hess_diag[ia] -= w
            hess_diag[ib] -= w
        max_step = 0.0
        for i in range(k):
            step = grad[i] / hess_diag[i]
            beta[i] -= 0.5 * step
```

针对静态冻结的大模型快照，联立全量双盲成对投票最大化全局凹对数似然函数，彻底消除增量在线 Elo 对比赛输入顺序的敏感漂移。

## 大模型自动裁判三大固有偏见与反事实统计校准

![](fig/llm_judge_debias.svg){width=55%}

未校准自动裁判存在位置、冗长与同源自我偏好三大偏见，需经双向位置交换、反事实等长回归、细粒度量表及双盲专家金标集联合校准。

## 双向位置交换与长度控制胜率回归实现

```python
    raw_fwd_win = sum(float(d["fwd_a_score"]) for d in duels) / n
    y_swapped = [0.5 * (float(d["fwd_a_score"]) + float(d["rev_a_score"])) for d in duels]
    swapped_win = sum(y_swapped) / n
    z_len = [float(d["len_diff"]) / len_scale for d in duels]

    # 使用牛顿迭代拟合 P(A > B | len_diff) = sigmoid(theta0 + theta_len * z_len)
    theta0 = 0.0
    theta_len = 0.0
    for _ in range(25):
        g0 = 0.0
        g1 = -l2_reg * theta_len
```

正反双向评判均值将顺位翻转折算为平局，随后用逻辑回归分离字数差斜率 $\theta_L$ 并置 $\Delta L = 0$ 输出反事实等长净胜率 $\sigma(\theta_0)$。

## 四级渐进上线防线与生产分布漂移监控飞轮

<!-- 大纲 上线发布与生产监控闭环 -->

![](fig/online_monitoring_loop.svg){width=57%}

生产上线依次跨越离线回归门禁、影子流量旁路回放、金丝雀阶梯灰度与隐式负反馈在线 A/B，并借分布漂移告警与脱敏坏例双路回流持续进化。

## 线上语义分桶群体稳定性指数 PSI 漂移检测

```python
    norm_p = sum(expected_probs)
    p_list = [max(p / norm_p, eps) for p in expected_probs]
    q_list = [max(c / total_actual, eps) for c in actual_counts]

    bucket_contribs = [(q - p) * math.log(q / p) for p, q in zip(p_list, q_list)]
    psi_total = sum(bucket_contribs)
    top_bucket = max(range(len(bucket_contribs)), key=lambda i: bucket_contribs[i])

    if psi_total < 0.10:
        status = "stable"
    elif psi_total < 0.25:
        status = "moderate"
    else:
        status = "critical"
```

监控流水线将线上查询嵌入投影至基准语义簇并核算对称散度 $\text{PSI}$，当 $\text{PSI} \ge 0.25$ 时锁定突增业务分桶触发告警与脱敏采样。

## 离线基准、开放裁判与生产监控全谱系对照

| 评测层级 | 核心评测任务 | 关键指标与统计方法 | 失真风险与工程防线 |
|---|---|---|---|
| 封闭概率与多选 | 保留语料与学科客观题 | `BPB`、似然与抽取准确率 | `BPB` 消词表假象，统一框架锁提示协议 |
| 推理代码与动态集 | 竞赛数理编程与时间戳新题 | 沙箱无偏 `pass@k`、新题得分 | 簇级自助法与配对麦克尼马尔检验辨真伪 |
| 双盲人类竞技场 | 开放式问答与方案写作 | `BT` 全局极大似然等级分 | 消除在线 Elo 顺序偏差，附自助置信带 |
| 去偏大模型裁判 | 高频检查点自动成对评判 | 双向交换与 `LC-WinRate` | 消位置与冗长偏见，专家金标 `Kappa` 校准 |
| 生产灰度与监控 | 真实用户多轮生产流量 | 影子尾延迟、隐式 A/B、`PSI` | 回归集守零退化，坏例脱敏双路回流飞轮 |

依托客观标尺与线上监控飞轮守住系统出口后，第 8.3.5 节将剖析提示、检索增强与上下文工程。
