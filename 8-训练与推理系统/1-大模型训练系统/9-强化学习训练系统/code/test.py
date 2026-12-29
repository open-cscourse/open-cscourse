#!/usr/bin/env python3
"""强化学习训练系统模拟器单元测试与文档代码块逐字一致性校验。"""

import os
import re
import sys

from rl_system_sim import (
    estimate_role_memory_gib,
    evaluate_is_stability,
    plan_bucketed_reshard,
    simulate_deployment_modes,
    simulate_partial_rollout,
)


def strip_trailing_comment(line: str) -> str:
    in_str: str | None = None
    for idx, ch in enumerate(line):
        if ch in ("'", '"'):
            if in_str is None:
                in_str = ch
            elif in_str == ch:
                in_str = None
        elif ch == "#" and in_str is None:
            return line[:idx].rstrip()
    return line.rstrip()


def verify_markdown_code_blocks(md_path: str, source_text: str) -> int:
    text = open(md_path, encoding="utf-8").read()
    blocks = re.findall(r"```python\n(.*?)```", text, flags=re.S)
    src_norm = "\n".join(ln.rstrip() for ln in source_text.splitlines())
    src_nocom = "\n".join(strip_trailing_comment(ln) for ln in source_text.splitlines())
    for idx, blk in enumerate(blocks, start=1):
        blk_norm = "\n".join(ln.rstrip() for ln in blk.strip("\n").splitlines())
        blk_nocom = "\n".join(
            strip_trailing_comment(ln) for ln in blk.strip("\n").splitlines()
        )
        if blk_norm not in src_norm and blk_nocom not in src_nocom:
            raise AssertionError(
                f"{os.path.basename(md_path)} 第 {idx} 个 Python 代码块与 code/rl_system_sim.py 不一致"
            )
    return len(blocks)


def main() -> int:
    here = os.path.dirname(os.path.abspath(__file__))
    sub_dir = os.path.dirname(here)
    sim_src = open(os.path.join(here, "rl_system_sim.py"), encoding="utf-8").read()

    # 1. PPO vs GRPO 显存账本校验
    mem = estimate_role_memory_gib(params_b=72.0, kv_gib=320.0)
    assert mem["ppo_total_gib"] > mem["grpo_total_gib"], "PPO 显存应高于省去 Critic 的 GRPO"
    assert abs(mem["ppo_total_gib"] - mem["grpo_total_gib"] - mem["critic_gib"]) < 0.2
    assert 0.35 <= mem["saved_ratio"] <= 0.45
    print(f"PASS 1: 72B 显存账本校验通过 (PPO {mem['ppo_total_gib']} GiB vs GRPO {mem['grpo_total_gib']} GiB)")

    # 2. 同卡时分 vs 分离式流水与配比失衡校验
    roll_times = [22.0, 24.0, 25.0, 26.0, 28.0, 30.0, 33.0, 92.0]
    balanced = simulate_deployment_modes(
        roll_times, full_cluster_train_s=15.0, switch_s=8.0, rdma_sync_s=2.0, rollout_gpu_ratio=0.70
    )
    skewed = simulate_deployment_modes(
        roll_times, full_cluster_train_s=15.0, switch_s=8.0, rdma_sync_s=2.0, rollout_gpu_ratio=0.40
    )
    assert balanced["speedup"] >= 1.8, "配比均衡的分离式异步流水应显著快于同卡同步模式"
    assert balanced["disagg_busy_ratio"] > balanced["coloc_busy_ratio"]
    assert balanced["disagg_total_s"] < skewed["disagg_total_s"], "卡池比例失衡应增加端到端耗时"
    print(f"PASS 2: 同卡与分离式部署模拟通过 (均衡加速比 {balanced['speedup']}x, 利用率 {balanced['disagg_busy_ratio']})")

    # 3. 长思维链木桶效应与跨轮截断续写校验
    lengths = [600, 800, 900, 1000, 1100, 1200, 1400, 1600, 2000, 9600]
    part = simulate_partial_rollout(lengths, budget_tokens=2400, num_workers=8, steps=6)
    assert part["sync_util"] < 0.35, "10% 超长样本应导致朴素同步采样利用率跌破 35%"
    assert part["partial_util"] > 0.95, "跨轮截断续写应消除长尾屏障气泡"
    assert part["long_answer_share"] >= 0.08, "续写机制应保留长回答防止短答案偏差"
    assert part["avg_policy_versions"] > 1.2, "长样本跨轮续写应反映多版本策略跨越"
    print(f"PASS 3: 长尾跨轮续写模拟通过 (利用率 {part['sync_util']} -> {part['partial_util']}, 长回答占比 {part['long_answer_share']})")

    # 4. 零落地分桶权重重同步校验
    shapes = [(f"layer_{i}_proj", 8192, 8192) for i in range(32)]
    reshard = plan_bucketed_reshard(shapes, train_dp_shards=16, infer_tp=4, bucket_mib=256.0)
    assert reshard["peak_buffer_mib"] <= 256.0
    assert reshard["memory_reduction"] == 16.0
    assert reshard["p2p_slice_count"] == 32 * 16 * 4
    print(f"PASS 4: 流式分桶权重重同步校验通过 (峰值缓冲 {reshard['peak_buffer_mib']} MiB, 降幅 {reshard['memory_reduction']}x)")

    # 5. 训练推理对数概率偏差与重要性采样截断稳定性校验
    diffs = [0.0018 if i % 25 != 0 else 0.22 for i in range(2048)]
    stab = evaluate_is_stability(diffs, tis_cap=1.2, icepop_tol=0.15)
    assert stab["raw_seq_ratio"] > 1e8, "长序列微差累积应导致未截断序列重要性比指数级发散"
    assert 1.0 <= stab["tis_mean_ratio"] <= 1.05
    assert abs(stab["icepop_kept_ratio"] - 0.96) < 1e-6
    print(f"PASS 5: 训练推理数值微差与重要性截断校验通过 (原始序列比 {stab['raw_seq_ratio']}, IcePop 保留率 {stab['icepop_kept_ratio']})")

    # 6. 正文与课件代码块逐字一致性校验
    for md_name in ("content.md", "slides.md"):
        md_file = os.path.join(sub_dir, md_name)
        if os.path.isfile(md_file):
            cnt = verify_markdown_code_blocks(md_file, sim_src)
            print(f"PASS 6-{md_name}: {cnt} 个 Python 代码块与真实源码逐字一致")

    return 0


if __name__ == "__main__":
    sys.exit(main())
