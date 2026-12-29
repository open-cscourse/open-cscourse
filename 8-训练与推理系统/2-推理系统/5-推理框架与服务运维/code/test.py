#!/usr/bin/env python3
"""Executable test suite for 8.2.5 Inference Frameworks and Serving Operations."""

from __future__ import annotations

import sys

sys.dont_write_bytecode = True

from pathlib import Path
import re

from serving_ops_sim import (
    RequestTrace,
    decide_autoscaling,
    estimate_decode_step_metrics,
    evaluate_goodput,
    plan_h100_kv_budget,
    simulate_workload_sweep,
)


def extract_python_blocks(md_text: str) -> list[str]:
    pattern = re.compile(r"```python\n(.*?)```", re.DOTALL)
    return [m.group(1).strip() for m in pattern.finditer(md_text)]


def test_kv_and_token_budget() -> None:
    b2048 = plan_h100_kv_budget(
        gpu_memory_utilization=0.90,
        max_num_batched_tokens=2048,
    )
    assert b2048["kv_pool_gib"] == 50.0, f"unexpected pool: {b2048}"
    assert b2048["max_kv_tokens"] == 409600, f"unexpected tokens: {b2048}"
    assert b2048["num_blocks"] == 25600, f"unexpected blocks: {b2048}"
    assert 45.0 < b2048["prefill_step_ms"] < 48.0

    b8192 = plan_h100_kv_budget(max_num_batched_tokens=8192)
    assert b8192["prefill_step_ms"] > 180.0
    print(
        "PASS test_kv_and_token_budget: "
        f"50.0 GiB KV pool -> {b2048['max_kv_tokens']} tokens ({b2048['num_blocks']} blocks), "
        f"2048-token chunk={b2048['prefill_step_ms']} ms vs 8192-token={b8192['prefill_step_ms']} ms"
    )


def test_dual_slo_goodput_cliff() -> None:
    knee = simulate_workload_sweep(13.0)
    over = simulate_workload_sweep(15.5)
    sat = simulate_workload_sweep(18.0)

    assert knee["slo_attainment"] == 1.0 and knee["goodput_rps"] == 13.0
    assert over["bare_tok_s"] >= knee["bare_tok_s"]
    assert over["goodput_rps"] < knee["goodput_rps"] * 0.5
    assert sat["bare_tok_s"] == over["bare_tok_s"] and sat["goodput_rps"] == 0.0

    sample = [
        RequestTrace(2048, 256, ttft_ms=320.0, tpot_p99_ms=38.0),
        RequestTrace(2048, 256, ttft_ms=640.0, tpot_p99_ms=42.0),
        RequestTrace(2048, 256, ttft_ms=310.0, tpot_p99_ms=68.0),
    ]
    res = evaluate_goodput(sample, window_sec=1.0, ttft_slo_ms=500.0, tpot_slo_ms=50.0)
    assert res["bare_rps"] == 3.0 and res["goodput_rps"] == 1.0
    print(
        "PASS test_dual_slo_goodput_cliff: "
        f"RPS=13.0 goodput={knee['goodput_rps']} req/s (100%), "
        f"RPS=15.5 bare={over['bare_tok_s']} tok/s but goodput={over['goodput_rps']} req/s, "
        f"RPS=18.0 goodput={sat['goodput_rps']} req/s"
    )


def test_kv_watermark_autoscaling() -> None:
    dec = estimate_decode_step_metrics(active_seqs=128, context_len=3072)
    kv_usage = dec["resident_tokens"] / 409600.0
    assert dec["sm_compute_util"] < 0.15
    assert kv_usage >= 0.95

    target_rep, reason = decide_autoscaling(
        current_replicas=2,
        sm_compute_util=dec["sm_compute_util"],
        kv_cache_usage=kv_usage,
        queued_prefill_tokens=512,
    )
    assert target_rep == 3 and "naive=2" in reason

    q_rep, q_reason = decide_autoscaling(
        current_replicas=2,
        sm_compute_util=0.40,
        kv_cache_usage=0.50,
        queued_prefill_tokens=8192,
    )
    assert q_rep == 3 and "scale_out" in q_reason

    in_rep, in_reason = decide_autoscaling(
        current_replicas=3,
        sm_compute_util=0.04,
        kv_cache_usage=0.20,
        queued_prefill_tokens=256,
    )
    assert in_rep == 2 and "scale_in" in in_reason
    print(
        "PASS test_kv_watermark_autoscaling: "
        f"decode SM util={dec['sm_compute_util']*100:.1f}% while KV={kv_usage*100:.1f}% "
        f"({dec['hbm_read_gb']} GB/step in {dec['step_ms']} ms) -> {reason}"
    )


def test_markdown_code_sync() -> None:
    root = Path(__file__).resolve().parent.parent
    sim_src = (root / "code" / "serving_ops_sim.py").read_text(encoding="utf-8")
    checked_blocks = 0
    for md_name in ("content.md", "slides.md"):
        md_path = root / md_name
        if not md_path.exists():
            continue
        blocks = extract_python_blocks(md_path.read_text(encoding="utf-8"))
        for idx, blk in enumerate(blocks, 1):
            assert blk in sim_src, (
                f"{md_name} python block #{idx} does not match code/serving_ops_sim.py:\n{blk}"
            )
            checked_blocks += 1
    print(f"PASS test_markdown_code_sync: verified {checked_blocks} Python blocks verbatim")


if __name__ == "__main__":
    test_kv_and_token_budget()
    test_dual_slo_goodput_cliff()
    test_kv_watermark_autoscaling()
    test_markdown_code_sync()
