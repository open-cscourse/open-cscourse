#!/usr/bin/env python3
"""强化学习后训练系统核心机制离散事件与数值稳定性模拟器（仅依赖 Python 3 标准库）。"""

import math


def estimate_role_memory_gib(params_b: float, kv_gib: float) -> dict[str, float]:
    """估算混合精度下 PPO 与 GRPO 四个模型角色的静态显存账本（单位 GiB）。"""
    bytes_per_gib = 1024.0 ** 3
    n_params = params_b * 1e9
    # 可训练角色：BF16 权重(2B) + BF16 梯度(2B) + FP32 主权重与 Adam 动量方差(12B) = 16B/参数
    trainable_gib = (n_params * 16.0) / bytes_per_gib
    # 冻结参考或推理权重：BF16 权重(2B/参数)
    frozen_gib = (n_params * 2.0) / bytes_per_gib
    ppo_total = trainable_gib * 2.0 + frozen_gib * 2.0 + kv_gib
    grpo_total = trainable_gib + frozen_gib * 2.0 + kv_gib
    return {
        "actor_gib": round(trainable_gib, 1),
        "critic_gib": round(trainable_gib, 1),
        "ref_plus_rollout_gib": round(frozen_gib * 2.0 + kv_gib, 1),
        "ppo_total_gib": round(ppo_total, 1),
        "grpo_total_gib": round(grpo_total, 1),
        "saved_ratio": round((ppo_total - grpo_total) / ppo_total, 3),
    }


def simulate_deployment_modes(
    worker_rollout_s: list[float],
    full_cluster_train_s: float,
    switch_s: float,
    rdma_sync_s: float,
    rollout_gpu_ratio: float = 0.70,
    steps: int = 8,
) -> dict[str, float]:
    """对比同卡时分同步部署与分离式有界陈旧异步流水的吞吐及设备有效利用率。"""
    n_workers = len(worker_rollout_s)
    max_roll = max(worker_rollout_s)
    mean_roll = sum(worker_rollout_s) / n_workers

    # 同卡时分复用：每步同步等待最慢采样完成，经显存睡眠切换后执行全集群训练
    coloc_step_s = max_roll + switch_s + full_cluster_train_s
    coloc_total_s = steps * coloc_step_s
    coloc_busy = (mean_roll + full_cluster_train_s) / coloc_step_s

    # 分离式异步流水：采样池跨步连续拉取提示词消除同步屏障，与训练池并行重叠
    roll_stage_s = mean_roll / rollout_gpu_ratio
    train_stage_s = full_cluster_train_s / (1.0 - rollout_gpu_ratio)
    pipe_stage_s = max(roll_stage_s, train_stage_s) + rdma_sync_s
    disagg_total_s = (
        roll_stage_s + rdma_sync_s + (steps - 1) * pipe_stage_s + train_stage_s
    )
    disagg_busy = (steps * (mean_roll + full_cluster_train_s)) / disagg_total_s

    return {
        "coloc_total_s": round(coloc_total_s, 1),
        "disagg_total_s": round(disagg_total_s, 1),
        "speedup": round(coloc_total_s / disagg_total_s, 2),
        "coloc_busy_ratio": round(coloc_busy, 3),
        "disagg_busy_ratio": round(disagg_busy, 3),
    }


def simulate_partial_rollout(
    prompt_lengths: list[int],
    budget_tokens: int,
    num_workers: int,
    steps: int,
) -> dict[str, float]:
    """对比朴素同步批次屏障与动态队列加跨轮截断续写（partial rollout）的采样效率。"""
    sync_done = 0
    sync_useful = 0
    sync_capacity = 0
    idx = 0
    for _ in range(steps):
        batch = [
            prompt_lengths[(idx + w) % len(prompt_lengths)]
            for w in range(num_workers)
        ]
        idx += num_workers
        wall = max(batch)
        sync_useful += sum(batch)
        sync_capacity += wall * num_workers
        sync_done += num_workers

    # 跨轮截断续写：设单步词元预算，空闲实例立即补入新请求，超预算长样本留存下轮续写
    carry: list[tuple[int, int, int]] = []
    cursor = 0
    part_useful = 0
    part_done: list[tuple[int, int]] = []
    for _ in range(steps):
        next_carry: list[tuple[int, int, int]] = []
        for _w in range(num_workers):
            rem_budget = budget_tokens
            while rem_budget > 0:
                if carry:
                    rem_tok, orig_len, ver_cnt = carry.pop(0)
                else:
                    orig_len = prompt_lengths[cursor % len(prompt_lengths)]
                    cursor += 1
                    rem_tok, ver_cnt = orig_len, 0
                run = min(rem_budget, rem_tok)
                rem_budget -= run
                rem_tok -= run
                part_useful += run
                if rem_tok == 0:
                    part_done.append((orig_len, ver_cnt + 1))
                else:
                    next_carry.append((rem_tok, orig_len, ver_cnt + 1))
        carry.extend(next_carry)

    part_capacity = steps * budget_tokens * num_workers
    long_thresh = sorted(prompt_lengths)[int(0.85 * len(prompt_lengths))]
    long_share = sum(1 for L, _ in part_done if L >= long_thresh) / max(len(part_done), 1)
    avg_versions = sum(v for _, v in part_done) / max(len(part_done), 1)
    return {
        "sync_util": round(sync_useful / sync_capacity, 3),
        "partial_util": round(part_useful / part_capacity, 3),
        "sync_completed": sync_done,
        "partial_completed": len(part_done),
        "long_answer_share": round(long_share, 3),
        "avg_policy_versions": round(avg_versions, 2),
    }


def plan_bucketed_reshard(
    param_shapes: list[tuple[str, int, int]],
    train_dp_shards: int,
    infer_tp: int,
    bucket_mib: float,
    elem_bytes: int = 2,
) -> dict[str, float]:
    """规划从训练 FSDP 行分片到推理张量并行切分的零落地流式分桶重同步。"""
    bucket_limit = int(bucket_mib * 1024 * 1024)
    total_bytes = 0
    buckets: list[int] = []
    cur_bytes = 0
    mapped_slices = 0

    for _name, rows, cols in param_shapes:
        if rows % train_dp_shards != 0 or cols % infer_tp != 0:
            raise ValueError("参数维度必须整除训练分片数与推理张量并行度")
        p_bytes = rows * cols * elem_bytes
        total_bytes += p_bytes
        if cur_bytes > 0 and cur_bytes + p_bytes > bucket_limit:
            buckets.append(cur_bytes)
            cur_bytes = 0
        cur_bytes += p_bytes
        mapped_slices += train_dp_shards * infer_tp

    if cur_bytes > 0:
        buckets.append(cur_bytes)

    peak_mib = max(buckets) / (1024.0 * 1024.0)
    full_mib = total_bytes / (1024.0 * 1024.0)
    return {
        "num_buckets": len(buckets),
        "full_model_mib": round(full_mib, 1),
        "peak_buffer_mib": round(peak_mib, 1),
        "memory_reduction": round(full_mib / peak_mib, 1),
        "p2p_slice_count": mapped_slices,
    }


def evaluate_is_stability(
    token_logprob_diffs: list[float],
    tis_cap: float = 1.2,
    icepop_tol: float = 0.15,
) -> dict[str, float]:
    """量化训练与推理对数概率微差在长序列上的指数放大，以及 TIS 和 IcePop 的稳定效果。"""
    seq_log_sum = sum(token_logprob_diffs)
    raw_seq_ratio = math.exp(min(seq_log_sum, 80.0))

    token_ratios = [math.exp(d) for d in token_logprob_diffs]
    tis_ratios = [min(r, tis_cap) for r in token_ratios]
    lo, hi = 1.0 - icepop_tol, 1.0 + icepop_tol
    icepop_ratios = [r if lo <= r <= hi else 0.0 for r in token_ratios]
    kept_fraction = sum(1 for r in icepop_ratios if r > 0.0) / len(token_ratios)

    return {
        "raw_seq_ratio": round(raw_seq_ratio, 2),
        "max_token_ratio": round(max(token_ratios), 4),
        "tis_mean_ratio": round(sum(tis_ratios) / len(tis_ratios), 4),
        "icepop_kept_ratio": round(kept_fraction, 3),
    }


if __name__ == "__main__":
    mem = estimate_role_memory_gib(params_b=72.0, kv_gib=320.0)
    print("72B 显存账本:", mem)
    roll_times = [22.0, 24.0, 25.0, 26.0, 28.0, 30.0, 33.0, 92.0]
    dep = simulate_deployment_modes(roll_times, 15.0, switch_s=8.0, rdma_sync_s=2.0)
    print("部署模式对比:", dep)
    lengths = [600, 800, 900, 1000, 1100, 1200, 1400, 1600, 2000, 9600]
    part = simulate_partial_rollout(lengths, budget_tokens=2400, num_workers=8, steps=6)
    print("跨轮续写对比:", part)
    shapes = [(f"layer_{i}_proj", 8192, 8192) for i in range(32)]
    reshard = plan_bucketed_reshard(shapes, train_dp_shards=16, infer_tp=4, bucket_mib=256.0)
    print("流式重同步:", reshard)
    diffs = [0.0018 if i % 25 != 0 else 0.22 for i in range(2048)]
    stab = evaluate_is_stability(diffs)
    print("重要性比稳定性:", stab)
