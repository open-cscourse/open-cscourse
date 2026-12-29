#!/usr/bin/env python3
"""Automated quantitative and verbatim-snippet tests for 8.2.1."""

import os
import re
import sys

sys.dont_write_bytecode = True

from serving_sim import (  # noqa: E402
    BatchCostModel,
    BatchPolicy,
    CascadeConfig,
    evaluate_cascade,
    find_peak_goodput,
    generate_poisson_arrivals,
    kv_cache_bytes_per_token,
    simulate_batching,
)


def extract_fenced_blocks(md_path: str) -> list[str]:
    text = open(md_path, encoding="utf-8").read()
    blocks: list[str] = []
    in_block = False
    cur: list[str] = []
    for line in text.splitlines():
        if re.match(r"^\s*```", line):
            if not in_block:
                in_block = True
                cur = []
            else:
                in_block = False
                blocks.append("\n".join(cur).strip())
        elif in_block:
            cur.append(line)
    return blocks


def test_kv_cache_anchor() -> None:
    kv_bytes = kv_cache_bytes_per_token(
        num_layers=32, num_kv_heads=8, head_dim=128, dtype_bytes=2
    )
    assert kv_bytes == 131072, f"Expected 131072 B, got {kv_bytes}"
    assert kv_bytes // 1024 == 128
    print("PASS 1: 8B GQA per-token KV cache footprint equals 128 KiB")


def test_device_cloud_cascade() -> None:
    cfg = CascadeConfig()
    pure_cloud_ms = cfg.wan_rtt_ms + cfg.cloud_ms
    assert abs(pure_cloud_ms - 49.5) < 1e-6
    res = evaluate_cascade(0.20, cfg)
    assert abs(res["avg_ms"] - 14.4) < 1e-6, f"Unexpected avg_ms: {res}"
    assert abs(res["cloud_qps_saving"] - 0.80) < 1e-6
    assert abs(res["accuracy"] - 0.9712) < 1e-6
    print("PASS 2: Device-cloud cascade cuts average latency to 14.4 ms and saves 80% cloud QPS")


def test_light_load_behavior() -> None:
    cost = BatchCostModel(base_ms=3.20, per_item_ms=0.25)
    arr = generate_poisson_arrivals(50.0, count=5000, seed=42)
    r_serial = simulate_batching(arr, cost, BatchPolicy("serial", 1, 0.0), slo_ms=25.0)
    r_fixed = simulate_batching(
        arr, cost, BatchPolicy("fixed16", 16, float("inf"), 16), slo_ms=25.0
    )
    r_dyn = simulate_batching(arr, cost, BatchPolicy("dyn16", 16, 3.0), slo_ms=25.0)
    assert r_serial["p99_ms"] < 10.0 and r_serial["slo_attainment"] == 1.0
    assert r_fixed["p99_ms"] > 400.0 and r_fixed["slo_attainment"] < 0.20
    assert r_dyn["p99_ms"] < 9.0 and r_dyn["slo_attainment"] == 1.0
    print("PASS 3: Light-load (50 QPS) dynamic batching avoids fixed-batch stall")


def test_high_load_and_pareto() -> None:
    cost = BatchCostModel(base_ms=3.20, per_item_ms=0.25)
    arr = generate_poisson_arrivals(2100.0, count=5000, seed=42)
    r_serial = simulate_batching(arr, cost, BatchPolicy("serial", 1, 0.0), slo_ms=25.0)
    r_dyn16 = simulate_batching(arr, cost, BatchPolicy("dyn16", 16, 3.0), slo_ms=25.0)
    r_dyn32 = simulate_batching(arr, cost, BatchPolicy("dyn32", 32, 5.0), slo_ms=25.0)
    r_over = simulate_batching(arr, cost, BatchPolicy("over64", 64, 16.0), slo_ms=25.0)
    assert r_serial["goodput_qps"] == 0.0 and r_serial["p99_ms"] > 5000.0
    assert r_dyn16["p99_ms"] <= 25.0 and r_dyn16["goodput_qps"] > 2090.0
    assert r_dyn32["p99_ms"] < 18.0 and r_dyn32["goodput_qps"] > 2095.0
    assert r_over["p99_ms"] > 25.0 and r_over["goodput_qps"] < 1700.0
    print("PASS 4: High-load (2100 QPS) dynamic batching sustains > 2090 QPS goodput within SLO")

    p_b1 = find_peak_goodput(cost, BatchPolicy("b1", 1, 0.0), slo_ms=25.0)
    p_b32 = find_peak_goodput(cost, BatchPolicy("b32", 32, 5.0), slo_ms=25.0)
    p_b64_over = find_peak_goodput(cost, BatchPolicy("b64_w16", 64, 16.0), slo_ms=25.0)
    gain = p_b32["goodput_qps"] / p_b1["goodput_qps"]
    assert 17.0 <= gain <= 17.4, f"Expected ~17.2x gain, got {gain:.2f}x"
    assert p_b64_over["goodput_qps"] < p_b32["goodput_qps"] * 0.5
    print(f"PASS 5: Peak SLO-compliant goodput knee reaches {gain:.1f}x over serial baseline")


def test_verbatim_markdown_snippets() -> None:
    here = os.path.dirname(os.path.abspath(__file__))
    sub_dir = os.path.dirname(here)
    sim_src = open(os.path.join(here, "serving_sim.py"), encoding="utf-8").read()
    checked = 0
    for md_name in ("content.md", "slides.md"):
        md_path = os.path.join(sub_dir, md_name)
        blocks = extract_fenced_blocks(md_path)
        assert len(blocks) >= 2, f"Expected >= 2 code blocks in {md_name}"
        for i, blk in enumerate(blocks, 1):
            assert blk in sim_src, (
                f"Code block #{i} in {md_name} does not match serving_sim.py verbatim:\n{blk}"
            )
            checked += 1
    print(f"PASS 6: All {checked} fenced code blocks in content.md and slides.md match serving_sim.py verbatim")


if __name__ == "__main__":
    test_kv_cache_anchor()
    test_device_cloud_cascade()
    test_light_load_behavior()
    test_high_load_and_pareto()
    test_verbatim_markdown_snippets()
