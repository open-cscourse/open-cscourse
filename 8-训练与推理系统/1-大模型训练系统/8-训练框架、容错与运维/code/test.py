#!/usr/bin/env python3
"""Self-contained verification suite for 8.1.8 training fault tolerance & ops."""

import os
import re
import shutil
import sys

sys.dont_write_bytecode = True

from anomaly_triage import SpikeRecoveryController, locate_straggler_rank
from fault_tolerance_sim import (
    analytical_ettr,
    checkpoint_bytes_adamw,
    cluster_mtbf_hours,
    simulate_ettr,
    young_daly_interval,
)
from meta_sharding_verify import (
    ShardedParamSpec,
    compare_init_host_memory,
    verify_sharded_reduction_alignment,
)


def extract_python_fences(md_path: str) -> list[str]:
    text = open(md_path, encoding="utf-8").read()
    blocks = []
    in_py = False
    cur: list[str] = []
    for line in text.splitlines():
        if re.match(r"^\s*```python\s*$", line):
            in_py = True
            cur = []
            continue
        if in_py and re.match(r"^\s*```\s*$", line):
            in_py = False
            blocks.append("\n".join(cur).strip())
            continue
        if in_py:
            cur.append(line)
    return blocks


def test_mtbf_and_checkpoint_ledger() -> None:
    mtbf_16k = cluster_mtbf_hours(50000.0, 16384)
    assert 2.9 < mtbf_16k < 3.2, f"unexpected 16k-GPU MTBF: {mtbf_16k}"

    ckpt_100b = checkpoint_bytes_adamw(100_000_000_000)
    assert ckpt_100b == 1_400_000_000_000, f"expected 1.4 TB, got {ckpt_100b}"
    print(f"PASS 16384-GPU MTBF = {mtbf_16k:.2f} h; 100B AdamW checkpoint = {ckpt_100b / 1e12:.2f} TB")


def test_young_daly_and_ettr_evolution() -> None:
    mtbf_s = 3.0 * 3600.0  # 10800 s
    tau_serial = young_daly_interval(700.0, mtbf_s)
    tau_sharded = young_daly_interval(40.0, mtbf_s)
    tau_async = young_daly_interval(3.0, mtbf_s)
    assert 3880.0 < tau_serial < 3895.0
    assert 925.0 < tau_sharded < 935.0
    assert 250.0 < tau_async < 260.0

    sim_serial = simulate_ettr(5000.0, 3.0, ckpt_cost_s=700.0, restart_cost_s=600.0, seed=11)
    sim_sharded = simulate_ettr(5000.0, 3.0, ckpt_cost_s=40.0, restart_cost_s=300.0, seed=11)
    sim_async = simulate_ettr(5000.0, 3.0, ckpt_cost_s=3.0, restart_cost_s=35.0, seed=11)

    ana_async = analytical_ettr(tau_async, 3.0, mtbf_s, 35.0)
    assert sim_serial["ettr"] < 0.72
    assert 0.85 < sim_sharded["ettr"] < 0.92
    assert sim_async["ettr"] > 0.96
    assert abs(sim_async["ettr"] - ana_async) < 0.02
    print(
        f"PASS ETTR evolution: serial={sim_serial['ettr']:.3f}, "
        f"sharded={sim_sharded['ettr']:.3f}, async+standby={sim_async['ettr']:.3f}"
    )


def test_straggler_and_spike_controller() -> None:
    probes = []
    num_ranks = 8
    degraded = 5
    for i in range(num_ranks):
        for j in range(i + 1, num_ranks):
            lat = 42.0 if (i == degraded or j == degraded) else 12.0
            probes.append((i, j, lat))

    found = locate_straggler_rank(probes, num_ranks)
    assert found == degraded, f"expected rank {degraded}, got {found}"

    ctrl = SpikeRecoveryController(window_size=30, sigma_limit=7.0)
    ctrl.save_checkpoint(100)
    for step in range(101, 125):
        res = ctrl.observe_step(step, batch_id=step * 10, loss=2.1, grad_norm=1.0 + 0.02 * (step % 3))
        assert res["action"] == "continue"

    # Transient data spike at step 125
    spike1 = ctrl.observe_step(125, batch_id=1250, loss=6.8, grad_norm=19.5)
    assert spike1["action"] == "rollback_and_skip_batch"
    assert spike1["resume_step"] == 100
    assert 1250 in ctrl.skipped_batches

    # Healthy step after skipping poisoned batch resets consecutive rollback counter
    ok_after = ctrl.observe_step(101, batch_id=1251, loss=2.08, grad_norm=1.01)
    assert ok_after["action"] == "continue"

    # Persistent hardware SDC triggers consecutive spikes -> isolate hardware
    s_a = ctrl.observe_step(102, batch_id=1260, loss=float("nan"), grad_norm=float("inf"))
    assert s_a["action"] == "rollback_and_skip_batch"
    s_b = ctrl.observe_step(101, batch_id=1261, loss=9.5, grad_norm=35.0)
    assert s_b["action"] == "isolate_hardware_or_halt"
    print("PASS straggler rank localization & gradient-spike rollback state machine")


def test_meta_device_and_reduction_equivalence() -> None:
    # 100B parameter model sharded across 8 GPUs per node in BF16 (2 bytes)
    specs = [
        ShardedParamSpec("layers_proj", (80, 12500, 100000), dtype_bytes=2, shard_world_size=8)
    ]
    mem = compare_init_host_memory(specs, ranks_per_node=8)
    assert mem["naive_host_peak_bytes"] == 3_200_000_000_000  # 3.2 TB
    assert mem["meta_host_peak_bytes"] == 0
    assert mem["per_gpu_shard_bytes"] == 25_000_000_000  # 25 GB

    errs = verify_sharded_reduction_alignment()
    assert errs["fp32_rel_err"] < 1e-6
    assert errs["bf16_rel_err"] > 0.15
    print(
        f"PASS meta-device saves {mem['naive_host_peak_bytes'] / 1e12:.1f} TB host RAM; "
        f"FP32 reduction err={errs['fp32_rel_err']:.2e} vs BF16 err={errs['bf16_rel_err']:.2f}"
    )


def test_markdown_code_fences_verbatim() -> None:
    code_dir = os.path.dirname(os.path.abspath(__file__))
    sub_dir = os.path.dirname(code_dir)
    py_sources = []
    for fname in os.listdir(code_dir):
        if fname.endswith(".py") and fname != "test.py":
            py_sources.append(open(os.path.join(code_dir, fname), encoding="utf-8").read())

    checked = 0
    for md_name in ("content.md", "slides.md"):
        md_path = os.path.join(sub_dir, md_name)
        if not os.path.isfile(md_path):
            continue
        for blk in extract_python_fences(md_path):
            assert any(blk in src for src in py_sources), (
                f"Python block in {md_name} not found verbatim in code/*.py:\n{blk[:120]}"
            )
            checked += 1
    print(f"PASS {checked} markdown Python code blocks verified verbatim against code/*.py")


def cleanup_pycache() -> None:
    p = os.path.join(os.path.dirname(os.path.abspath(__file__)), "__pycache__")
    if os.path.isdir(p):
        shutil.rmtree(p, ignore_errors=True)


if __name__ == "__main__":
    try:
        test_mtbf_and_checkpoint_ledger()
        test_young_daly_and_ettr_evolution()
        test_straggler_and_spike_controller()
        test_meta_device_and_reduction_equivalence()
        test_markdown_code_fences_verbatim()
    finally:
        cleanup_pycache()
