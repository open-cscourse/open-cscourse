# 合成数据与后训练数据

## 本节逻辑脉络与核心问题

<!-- 大纲 合成数据的原理与方法 -->

![](fig/roadmap.svg){width=63%}

公开高质量人类语料逼近存量极限，复杂推理与价值对齐监督同样稀缺。本节依次剖析合成原理与崩溃防线、异构解耦合成系统及后训练三阶段数据工程。

## 三类合成范式、拒绝采样与多代模型崩溃防线

![](fig/collapse_vs_verified.svg){width=61%}

无验证闭环多代递归拟合会因有限抽样漏采与低温截断造成长尾灭绝即模型崩溃；引入外部确定性验证器执行 `pass@k` 拒绝采样并混配真实人类锚点可实现稳健增益。

## 无偏 pass@k 估计与验证锚点混配抑制分布坍塌

::: {.并排 left=45%}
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

```python
        for _ in range(samples_per_gen):
            if not use_verifier:
                chosen = _sample_mode()
            else:
                # 外部验证器在 k 次候选中优先保留贴合真实长尾稀缺知识的有效轨迹
                cands = [_sample_mode() for _ in range(k_candidates)]
                chosen = min(cands, key=lambda m: counts[m] / max(true_probs[m], 1e-9))
            counts[chosen] += 1.0

        synth_emp = [c / samples_per_gen for c in counts]
        cur_probs = [
            (1.0 - anchor_alpha) * ps + anchor_alpha * pt
            for ps, pt in zip(synth_emp, true_probs)
        ]
```
:::

组合无偏估计量消除经验通过率代入造成的有限样本偏差；外部验证筛选配合最低配比 $\alpha$ 的真实人类锚点分布可守住长尾模式存续。

## 前缀复用批推理与生成验证异构解耦系统架构

<!-- 大纲 合成数据系统 -->

![](fig/synthesis_system_arch.svg){width=63%}

离线合成免受毫秒级延迟约束，利用共享前缀键值缓存与超大并发批解码推高计算强度，并借持久化消息队列将 GPU 采样集群与千核 CPU 隔离沙箱验证池解耦。

## 前缀键值缓存与沙箱解耦的合格样本成本核算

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

前缀复用令数千词元共享上下文每题仅预填充一次，异步沙箱解耦消除慢速单测导致的 GPU 空转，大幅压低单条合格唯一样本成本 $(C_{\text{GPU}} + C_{\text{CPU}}) / (p_{\text{pass}} \cdot r_{\text{dedup}})$。

## MinHash 多路哈希签名抑制句式近似克隆

```python
def minhash_dedup_texts(
    texts: list[str], jaccard_threshold: float = 0.75, ngram: int = 3, num_perm: int = 32
) -> list[int]:
    """利用 MinHash 近似 Jaccard 相似度剔除句式雷同的合成样本，返回保留下标列表。"""
    kept_indices: list[int] = []
    kept_sigs: list[tuple[int, ...]] = []
    for idx, txt in enumerate(texts):
        sig = minhash_signature(txt, ngram=ngram, num_perm=num_perm)
        is_dup = any(
            sum(1 for a, b in zip(sig, old_sig) if a == b) / num_perm >= jaccard_threshold
            for old_sig in kept_sigs
        )
        if not is_dup:
            kept_indices.append(idx)
            kept_sigs.append(sig)
    return kept_indices
```

多路 `MinHash` 签名快速剔除词面近似重复样本，结合下游稠密语义嵌入聚类限额与饱和簇回传降权，防止模型反复产出同质高频句式。

## 后训练三阶段数据工程漏斗与全链路血缘治理

<!-- 大纲 后训练数据工程 -->

![](fig/posttrain_funnel_lineage.svg){width=63%}

后训练依次经 SFT 少而精指令与工具轨迹清洗、成对偏好一致性及长度配平对齐、RLVR 反黑客与最近发展区筛题，并由底层数据血缘账本统一溯源隔离。

## 偏好标注 Kappa 信度核验与 RLVR 最近发展区筛题

::: {.并排 left=46%}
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
:::

`Cohen's Kappa` 扣除随机巧合一致以把控偏好标注信度；RLVR 筛题剔除可猜中选择题并保留 $\hat{p} \in [p_{\min}, p_{\max}]$ 的非零梯度方差可学题目。

## 合成范式与后训练三阶段数据治理谱系对照

| 数据阶段或范式 | 核心数据形态 | 质量准入与验证机制 | 核心风险与系统防线 |
|---|---|---|---|
| 知识重写与指令演化 | 教材语料及深广度指令集 | 质量打分、`ROUGE-L` 去重 | 真实锚点配比 $\alpha$ 防模型崩溃 |
| 外部验证器拒绝采样 | 多路采样留存验证通过链 | 编译器单测、符号与证明核验 | 前缀复用加 GPU 与 CPU 沙箱解耦 |
| 有监督微调（SFT） | 多轮对话，仅助手词元算损失 | `LIMA` 复杂度分层、`JSON` 校验 | 均衡技能覆盖与精准安全拒答边界 |
| 偏好对齐（DPO/RLAIF） | 成对优选与劣选 $(x, y_w, y_l)$ | `Kappa/Alpha` 信度、宪法量表 | 成对长度分层配平与反阿谀纠偏 |
| 可验证奖励（RLVR） | 开放题加确定性核验器 $(x, V)$ | 离线试探筛最近发展区难度窗口 | 禁选择题、隔离单测防奖励黑客 |

依托不可变数据血缘清单完成许可证审计与评测去污后，第 8.3.4 节将剖析模型基准评测与线上质量监控体系。
