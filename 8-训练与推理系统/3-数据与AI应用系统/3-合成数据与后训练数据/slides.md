# 合成数据与后训练数据

## 递归模型坍塌机理与真实锚点防线
<!-- 大纲 合成机理与拒绝采样 -->

![](fig/model_collapse_anchor.svg){width=64%}

- 无外部验证闭环递归训练中，罕见模式以 $(1 - p_i)^N$ 概率漏采归零，叠加低温截断使第 10 代香农熵从 1.69 奈特坍缩至 0.03 奈特。
- 引入 $k = 4$ 外部验证筛选并保持 $\alpha = 0.25$ 的真实人类锚点语料混配后，第 10 代长尾模式全数存续且总变差距离压制在 0.009。

## 教材化知识重写与双轴受控指令演化

![](fig/evol_instruct_axes.svg){width=64%}

- 教材化知识重写以结构化主题种子将碎片化网页重构为概念清晰、推导连贯且附带例题的高信息密度教学语料。
- 指令演化从少量人工种子出发，沿增加约束深度的深度轴与跨学科迁移的广度轴受控变异，并经 ROUGE-L 去重淘汰退化指令。

## 外部确定性验证器与多路拒绝采样

![](fig/rejection_sampling_passk.svg){width=64%}

- 执行引导合成依托生成难而验证易的非对称性，对难题高温并行采样 $k$ 路，借编译器单测或形式化证明器剔除全部 $V = 0$ 的幻觉轨迹。
- 单次成功率 $p = 0.05$ 的长尾难题在扩展至 $k = 64$ 路采样时命中率跃升至 96.3%，将测试时搜索算力转化为下一轮微调参数能力。

## 多采样通过率无偏估计与良率权衡

::: {.并排 left=55%}
```python
def estimate_pass_at_k(n: int, c: int, k: int) -> float:
    """基于 n 次独立采样命中 c 次正确解，计算 pass@k 的无偏估计值。"""
    if n < k or k <= 0:
        raise ValueError("必须满足 n >= k >= 1")
    if n - c < k:
        return 1.0
    prod = 1.0
    for i in range(n - c + 1, n + 1):
        prod *= 1.0 - (k / i)
    return 1.0 - prod
```

直接将经验通过率 $\hat{p} = c / n$ 代入 $1 - (1 - \hat{p})^k$ 会产生有限样本偏差，无偏组合估计量 $1 - \binom{n-c}{k}/\binom{n}{k}$ 以连乘规避阶乘溢出。

当采样路数 $k \gg 1/p$ 时新增解题比例边际递减，系统需按题目预估难度分层分配采样预算，并结合 PRM 拦截中间逻辑跳步。
:::

## 前缀复用与异构解耦的合成系统架构
<!-- 大纲 异构解耦合成数据系统 -->

![](fig/disaggregated_synth_arch.svg){width=64%}

- 离线批合成免受毫秒级延迟约束，按共享长提示聚簇分桶并零拷贝复用前缀键值缓存，将并发解码批大小推高至 $B \ge 256$ 以抬升算术强度。
- 持久化异步消息队列切分 GPU 采样集群与千核级 CPU 沙箱池，沙箱借命名空间禁网、只读根、`cgroups` 配额与 `seccomp-bpf` 安全核验不可信代码。

## 前缀缓存与沙箱解耦的合格样本成本核算

::: {.并排 left=55%}
```python
    total_cands = num_prompts * k_samples
    if use_prefix_cache:
        prefill_tokens = num_prompts * (shared_prefix_tokens + k_samples * unique_prompt_tokens)
    else:
        prefill_tokens = total_cands * (shared_prefix_tokens + unique_prompt_tokens)
    decode_tokens = total_cands * gen_output_tokens
    total_gpu_tokens = prefill_tokens + decode_tokens

    pure_gpu_sec = total_gpu_tokens / gpu_tokens_per_sec
    total_cpu_sec = total_cands * cpu_verify_sec
    # 若未解耦而在 GPU 进程内同步等待慢速沙箱单测，GPU 空转时长将计入卡时账单
    effective_gpu_sec = pure_gpu_sec if decoupled_sandbox else (pure_gpu_sec + total_cpu_sec)
```

单条合格唯一样本有效成本满足 $C_{\text{eff}} = (C_{\text{GPU}} + C_{\text{CPU}}) / (p_{\text{pass}} \cdot r_{\text{dedup}})$。

在 10,000 题每题 16 路采样的账本中，前缀复用加异步沙箱解耦将总处理词元从 $4.8 \times 10^8$ 降至 $1.8 \times 10^8$，单位合格成本从 0.00294 美元降至 0.00049 美元。
:::

## 双层多样性去重与语义簇饱和度回传

![](fig/two_tier_dedup_feedback.svg){width=64%}

- 一级词面去重利用多路 MinHash 签名与 LSH 分桶在线性时间内拦截词面近似克隆，二级语义去重借稠密嵌入近邻聚类限制高密簇留存配额。
- 去重器将各语义簇实时饱和度回传给上游种子编排器，自动下调热门饱和主题权重并将采样算力导向稀疏长尾领域。

## 有监督微调损失掩码与成对偏好去偏
<!-- 大纲 后训练数据与血缘治理 -->

![](fig/preference_length_debias.svg){width=64%}

- 有监督微调对系统提示、用户提问与工具返回观察施加零权重掩码，仅对助手词元反传梯度，并按 LIMA 少而精准则校验多轮 JSON 工具轨迹。
- 成对偏好对齐 $(x, y_w, y_l)$ 通过一致性门禁与宪法量表把控信度，并借长度分层配平与反事实纠偏样本消除冗长偏见及阿谀奉承偏见。

## 偏好标注一致性核验与长度配平机制

::: {.并排 left=55%}
```python
def cohens_kappa(rater_a: list[int], rater_b: list[int]) -> float:
    """计算两名偏好标注员离散评判结果的 Cohen's Kappa 一致性系数。"""
    if len(rater_a) != len(rater_b) or not rater_a:
        raise ValueError("两名标注员的标注序列长度必须一致且非空")
    n = len(rater_a)
    p_obs = sum(1 for a, b in zip(rater_a, rater_b) if a == b) / n
    labels = set(rater_a) | set(rater_b)
    p_exp = sum(
        (rater_a.count(lbl) / n) * (rater_b.count(lbl) / n) for lbl in labels
    )
    if abs(1.0 - p_exp) < 1e-12:
        return 1.0
    return (p_obs - p_exp) / (1.0 - p_exp)
```

Kappa 系数 $(p_o - p_e) / (1 - p_e)$ 扣除随机巧合一致期望，生产双盲抽检一般要求 $\kappa \ge 0.60$ 以清退低信度噪声批次。

成对长度配平算子剔除单对长度悬殊的废话膨胀样本并令优劣均长持平，切断 DPO 训练中的字数统计捷径。
:::

## 可验证奖励题库筛选与数据血缘门禁

![](fig/rlvr_zpd_provenance.svg){width=64%}

- RLVR 题库预先剔除可随机猜中的选择题并为代码题配备受保护隐藏属性单测，阻断硬编码特判与绕过断言的奖励黑客漏洞。
- 底层 DAG 数据血缘账本串联源 URI 许可证白名单、提示词 SHA-256 哈希与 13-gram 加向量双向评测去污门禁，支撑合规审计与坏例精准回滚。

## 最近发展区难度窗口离线筛题实现

::: {.并排 left=55%}
```python
    for prob in problems:
        if prob.get("is_multiple_choice", False):
            continue
        if prob.get("kind") == "code" and prob.get("num_tests", 0) < min_unit_tests:
            continue
        k_rollouts = int(prob["k_rollouts"])
        c_pass = int(prob["c_pass"])
        p_hat = c_pass / k_rollouts
        if p_min <= p_hat <= p_max:
            reward_var = p_hat * (1.0 - p_hat)
            enriched = dict(prob)
            enriched["pass_rate"] = p_hat
            enriched["reward_variance"] = reward_var
            curated.append(enriched)
```

组内全对（$\hat{p} = 1.0$）与组内全错（$\hat{p} = 0.0$）题目的奖励方差 $\hat{p}(1-\hat{p})$ 均为零，在 GRPO 组归一化中无法产生有效策略梯度。

在 50,000 题账本中仅保留 $\hat{p} \in [0.125, 0.875]$ 的 15,000 道最近发展区题目，单轮采样词元缩减 70%，有效采样算力利用率提升 3.33 倍。
:::

## 合成范式与后训练数据治理全景对照

| 数据阶段或范式 | 核心数据形态 | 质量准入与验证机制 | 核心风险与系统防线 |
| --- | --- | --- | --- |
| 知识重写与指令演化 | 结构化教材及深广度指令集 | 质量打分、ROUGE-L 去重 | 真实锚点配比 $\alpha$ 防模型坍塌 |
| 外部验证器拒绝采样 | 多路采样留存验证通过链 | 编译器单测、符号与证明核验 | 前缀缓存复用加 GPU 与 CPU 沙箱解耦 |
| 有监督微调（SFT） | 多轮对话，仅助手词元算损失 | LIMA 复杂度分层、JSON 校验 | 均衡技能覆盖与精准安全拒答边界 |
| 偏好对齐（DPO / RLAIF） | 成对优选与劣选 $(x, y_w, y_l)$ | Kappa 信度门禁、宪法量表 | 成对长度分层配平与反阿谀纠偏 |
| 可验证奖励（RLVR） | 开放题加确定性核验器 $(x, V)$ | 离线试探筛最近发展区窗口 | 禁选择题、隔离隐藏单测防奖励黑客 |

依托不可变 DAG 数据血缘清单完成许可证合规与评测集双向去污后，下一小节将展开模型基准评测与线上质量监控体系。
