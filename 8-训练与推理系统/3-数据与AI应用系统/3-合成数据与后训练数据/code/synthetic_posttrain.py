"""8.3.3 合成数据与后训练数据教学示意代码（纯 Python 标准库实现）。"""
from __future__ import annotations

import hashlib
import math
import random
from typing import Any


def shannon_entropy(probs: list[float]) -> float:
    """计算离散概率分布的香农熵（单位为奈特 nat）。"""
    return -sum(p * math.log(p) for p in probs if p > 0.0)


def distribution_variance(probs: list[float]) -> float:
    """计算离散模式位置在分布 probs 下的位置方差，衡量分布宽度与尾部延展度。"""
    mean_idx = sum(i * p for i, p in enumerate(probs))
    return sum(((i - mean_idx) ** 2) * p for i, p in enumerate(probs))


def simulate_recursive_retraining(
    true_probs: list[float],
    num_generations: int,
    samples_per_gen: int,
    temperature: float = 0.85,
    use_verifier: bool = False,
    k_candidates: int = 4,
    anchor_alpha: float = 0.0,
    seed: int = 42,
) -> list[dict[str, float]]:
    """模拟多代递归合成重训练的分布演化，对比无验证模型崩溃与验证加人类锚点混配。"""
    rng = random.Random(seed)
    num_modes = len(true_probs)
    tail_indices = [i for i, p in enumerate(true_probs) if p < 0.03]
    cur_probs = list(true_probs)
    history: list[dict[str, float]] = []

    for gen in range(num_generations + 1):
        tv_dist = 0.5 * sum(abs(p - q) for p, q in zip(cur_probs, true_probs))
        surviving_tails = sum(1 for idx in tail_indices if cur_probs[idx] > 1e-12)
        history.append(
            {
                "generation": float(gen),
                "entropy": shannon_entropy(cur_probs),
                "variance": distribution_variance(cur_probs),
                "surviving_tails": float(surviving_tails),
                "tv_distance": tv_dist,
            }
        )
        if gen == num_generations:
            break

        # 低温采样会锐化高概率主峰并压低罕见长尾抽中率
        sharpened = [p ** (1.0 / temperature) if p > 0.0 else 0.0 for p in cur_probs]
        z_norm = sum(sharpened)
        decode_probs = [w / z_norm for w in sharpened]

        counts = [0.0] * num_modes
        cdf: list[float] = []
        acc = 0.0
        for p in decode_probs:
            acc += p
            cdf.append(acc)

        def _sample_mode() -> int:
            u = rng.random()
            for idx, bound in enumerate(cdf):
                if u <= bound:
                    return idx
            return num_modes - 1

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
    return history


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


def account_synthesis_pipeline_cost(
    num_prompts: int,
    k_samples: int,
    shared_prefix_tokens: int,
    unique_prompt_tokens: int,
    gen_output_tokens: int,
    gpu_tokens_per_sec: float,
    gpu_price_per_hour: float,
    cpu_verify_sec: float,
    cpu_core_price_per_hour: float,
    pass_rate: float,
    dedup_keep_rate: float,
    use_prefix_cache: bool = True,
    decoupled_sandbox: bool = True,
) -> dict[str, float]:
    """核算大规模合成数据流水线的词元开销、异构资源耗时与单条合格唯一样本成本。"""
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

    gpu_cost = (effective_gpu_sec / 3600.0) * gpu_price_per_hour
    cpu_cost = (total_cpu_sec / 3600.0) * cpu_core_price_per_hour
    qualified_unique = total_cands * pass_rate * dedup_keep_rate
    cost_per_qualified = (gpu_cost + cpu_cost) / max(qualified_unique, 1e-9)
    return {
        "total_gpu_tokens": float(total_gpu_tokens),
        "gpu_hours": effective_gpu_sec / 3600.0,
        "cpu_core_hours": total_cpu_sec / 3600.0,
        "qualified_unique_samples": qualified_unique,
        "cost_per_qualified": cost_per_qualified,
    }


def minhash_signature(text: str, ngram: int = 3, num_perm: int = 32) -> tuple[int, ...]:
    """提取文本字符 n-gram 集合并计算确定性多路 MinHash 签名。"""
    norm = " ".join(text.lower().split())
    shingles = {
        norm[i : i + ngram] for i in range(max(1, len(norm) - ngram + 1))
    }
    sig: list[int] = []
    for perm_id in range(num_perm):
        prefix = f"{perm_id}#".encode("utf-8")
        min_h = min(
            int.from_bytes(
                hashlib.blake2b(prefix + sh.encode("utf-8"), digest_size=8).digest(),
                "little",
            )
            for sh in shingles
        )
        sig.append(min_h)
    return tuple(sig)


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


def filter_length_balanced_pairs(
    pairs: list[dict[str, str]],
    max_rel_diff: float = 0.25,
    max_mean_diff_chars: float = 15.0,
) -> list[dict[str, str]]:
    """筛除单对长度悬殊样本并贪心平衡正负长度差，抑制偏好对齐中的冗长偏见。"""
    bounded: list[tuple[int, dict[str, str]]] = []
    for item in pairs:
        lw, ll = len(item["chosen"]), len(item["rejected"])
        rel = abs(lw - ll) / max(lw, ll, 1)
        if rel <= max_rel_diff:
            bounded.append((lw - ll, item))

    selected: list[dict[str, str]] = []
    cum_diff = 0
    # 每次挑选令累计长度差绝对值最小的候选对，把批次整体长度偏差压向零
    remaining = list(bounded)
    while remaining:
        best_idx = min(
            range(len(remaining)),
            key=lambda i: abs(cum_diff + remaining[i][0]),
        )
        diff, chosen_pair = remaining.pop(best_idx)
        new_count = len(selected) + 1
        if abs(cum_diff + diff) / new_count <= max_mean_diff_chars:
            cum_diff += diff
            selected.append(chosen_pair)
    return selected


def filter_rlvr_prompts_by_difficulty(
    problems: list[dict[str, Any]],
    p_min: float = 0.125,
    p_max: float = 0.875,
    min_unit_tests: int = 3,
) -> list[dict[str, Any]]:
    """剔除可猜中选择题与弱测试集漏洞，筛选处于基座最近发展区难度窗口的 RLVR 题目。"""
    curated: list[dict[str, Any]] = []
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
    curated.sort(key=lambda item: item["reward_variance"], reverse=True)
    return curated


def build_provenance_record(
    sample_id: str,
    source_uri: str,
    source_license: str,
    generator_model: str,
    prompt_template: str,
    sample_text: str,
    verifier_id: str,
    allowed_licenses: set[str],
    eval_benchmark_ngrams: set[str],
    ngram_size: int = 13,
) -> dict[str, Any]:
    """生成合成或后训练样本的数据血缘清单，并执行许可证合规与评测集去污染核查。"""
    prompt_hash = hashlib.sha256(prompt_template.encode("utf-8")).hexdigest()[:16]
    lineage_payload = "|".join(
        [sample_id, source_uri, source_license, generator_model, prompt_hash, verifier_id]
    )
    lineage_digest = hashlib.sha256(lineage_payload.encode("utf-8")).hexdigest()[:24]
    license_ok = source_license in allowed_licenses

    tokens = sample_text.lower().split()
    sample_ngrams = {
        " ".join(tokens[i : i + ngram_size])
        for i in range(max(0, len(tokens) - ngram_size + 1))
    }
    contaminated = bool(sample_ngrams & eval_benchmark_ngrams)
    return {
        "sample_id": sample_id,
        "prompt_hash": prompt_hash,
        "lineage_digest": lineage_digest,
        "license_ok": license_ok,
        "contaminated": contaminated,
        "admitted": license_ok and (not contaminated),
    }
