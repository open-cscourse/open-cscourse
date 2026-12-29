# 模型评测

## 异构词表困惑度倒挂与每字节比特数归一化
<!-- 大纲 大模型基准评测 -->

![](fig/bpb_tokenizer_norm.svg){width=64%}

- 大词表分词器将多字节词组打包为单个词元，缩短序列总词元数的同时扩大单步分类词表空间，使强模型在每词元困惑度 PPL 上反而出现表面读数劣势。
- 每字节比特数 BPB 改以恒定不变的原始 UTF-8 字节数为归一化分母，将 400000 B 语料上的模型对比还原为无损算术编码极限（0.7754 bit/B 优于 0.8566 bit/B）。

## 动态时间窗抗污染截取与隔离沙箱执行验证

![](fig/sandbox_dynamic_cutoff.svg){width=64%}

- 静态公开基准受古德哈特定律支配易被网络改写语料污染，动态基准仅截取发布时间戳晚于模型训练截止期的原创竞赛新题，从时间因果上根绝背诵虚高。
- 代码与数理任务摒弃高抖动的单次贪心解码，在正温度下独立采样多条候选送入隔离 CPU 容器沙箱执行隐藏单元测试，并以超几何无偏公式核算通过率。

## 跨词表 BPB 换算与超几何无偏采样实现

::: {.并排 left=55%}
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

左栏以原始字节数与 $\ln 2$ 换底输出跨词表公平的 BPB；右栏以连乘计算 $1 - \binom{n-c}{k}/\binom{n}{k}$，避免阶乘溢出并消除直接代入经验成功率的有限样本向下偏差。

## 配对麦克尼马尔检验剥离共性题目方差

![](fig/paired_mcnemar_variance.svg){width=64%}

- 有限容量题库自带二项抽样误差，未配对独立检验把两模型同对（1860 题）与同错（580 题）的共性方差重复计入噪声，导致 1.21% 的标准误掩盖 +1.20% 的改进。
- 逐题配对麦克尼马尔检验在作差中精确抵消共性项，仅围绕 60 道胜负分歧题核算方差，将标准误压缩近四倍至 0.31%，以 $p < 0.001$ 确证真实性能跃升。

## 配对显著性检验与题目簇级自助法实现

::: {.并排 left=55%}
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

左栏聚焦分歧题对 $(n_{01}, n_{10})$ 计算带连续性校正的配对卡方检验；右栏以单题簇为抽样单元做有放回自助重采样，诚实计入同题多次采样间的强正相关性。

## 双盲竞技场布拉德利-特里全局极大似然拟合
<!-- 大纲 开放生成竞技场与自动裁判 -->

![](fig/arena_bt_vs_elo.svg){width=64%}

- 传统增量在线 Elo 按对局到达次序逐步局部修正，赋予近期比赛更高隐式权重，将 120 场循环赛日志逆序重放即会产生高达 228.6 分的顺序漂移。
- 参评大模型均为静态冻结的权重快照，竞技场联立全量双盲成对投票一次性最大化严格凹的全局对数似然函数，获得严格顺序不变的唯一全局等级分。

## 大模型自动裁判三大偏见与反事实统计校准

![](fig/judge_debias_pipeline.svg){width=64%}

- 未校准自动裁判普遍携带偏爱首位的顺位偏见、偏爱长篇套话的冗长偏见及偏袒同系文风的自我偏好偏见，使啰嗦弱模型单向原始胜率虚高至 71.7%。
- 依次施加正反双向位置交换（回落至 59.2%）与反事实等长逻辑回归置 $\Delta L = 0$（还原至 31.5%），配合异源多裁判量表与双盲专家金标集构建可信自动标尺。

## 全局等级分牛顿求解与长度控制胜率回归

::: {.并排 left=55%}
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
:::

左栏通过批量牛顿步与均值归零约束求解全局凹似然实力参数；右栏对双向交换得分拟合含篇幅差协变量的逻辑回归，以 $\sigma(\theta_0)$ 提取反事实等长净胜率。

## 跨越离线线上鸿沟的四级渐进上线防线
<!-- 大纲 生产灰度发布与漂移监控 -->

![](fig/progressive_rollout_gates.svg){width=64%}

- 真实口语噪声、多轮追问误差累积、高峰期延迟 SLO 超时截断以及生产 FP8 或 INT4 量化算子数值偏差，共同造成了离线高分模型上线后的体验鸿沟。
- 生产发布依次经历史故障离线回归集守住红线零退化、经影子流量异步双写零风险压测尾延迟、经金丝雀阶梯灰度挂载秒级熔断，再由隐式信号在线 A/B 拍板转正。

## 线上语义分桶漂移告警与隐私脱敏回流飞轮

![](fig/psi_drift_flywheel.svg){width=64%}

- 线上监控管道将实时提问嵌入投影至 $K$ 个基准业务语义分桶并持续核算群体稳定性指数 PSI，一旦 $\text{PSI} \ge 0.25$ 即触发严重漂移告警并锁定突增业务靶区。
- 捕获的高漂移与隐式负反馈失利会话先行自动化擦除个人隐私与企业密钥并剥离检索截断原因，随后双路沉淀至离线回归测试集与后训练对齐种子池。

## 语义分桶群体稳定性指数 PSI 漂移检测实现

::: {.并排 left=55%}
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

每个语义分桶的对称散度项 $(q_b - p_b)\ln(q_b / p_b)$ 恒为非负实数，能够同时捕捉冷门业务流量突增与常规主题流量萎缩。在 10000 条线上查询账本中，跨境合规分桶占比由基准 5% 跃升至 20%，单桶贡献 0.2079 推高总指数至 0.3012，自动触发 `"critical"` 告警并精确定位第五号分桶。
:::

## 全链路六层大模型评测与生产监控对照

| 评测层级 | 核心评测任务 | 关键指标与统计工具 | 失真风险与系统防线 |
|---|---|---|---|
| 封闭概率与多选 | 保留语料与学科客观题 | 每字节比特数 BPB、抽取准确率 | 恒定字节分母消词表假象，统一框架固化协议 |
| 沙箱与动态新题 | 数理编程与时间戳竞赛题 | 隔离单测无偏 $\text{pass@}k$、未来新题分 | 时间因果阻断污染，多采样消除贪心解码抖动 |
| 有限样本显著性 | 多采样题库与两模型同卷对比 | 题目簇级自助法 CI、配对麦克尼马尔 | 簇重采样计入题内相关，配对抵消共性题方差 |
| 双盲人类竞技场 | 开放式问答与长文方案咨询 | BT 全局极大似然等级分及自助置信带 | 全局凹似然消除增量在线 Elo 到达顺序漂移 |
| 去偏大模型裁判 | 高频检查点自动成对裁决 | 双向位置交换与长度控制 LC-WinRate | 反事实等长回归消冗长偏见，专家金标校准 |
| 渐进灰度与监控 | 千万级真实用户多轮生产流量 | 影子尾延迟、隐式信号 A/B、分桶 PSI | 回归门禁守零退化，失利坏例脱敏双路回流 |

铸造好客观抗污染的出口评测标尺并建立线上漂移回流闭环后，下一小节将转向运行期输入侧的提示工程、检索增强生成与复杂上下文工程。
