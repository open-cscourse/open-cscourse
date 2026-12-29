#!/usr/bin/env python3
"""Verification suite for Section 8.2.2 LLM inference simulator and code excerpts."""

from __future__ import annotations

import os
import re
import shutil
import sys

sys.dont_write_bytecode = True

HERE = os.path.dirname(os.path.abspath(__file__))
SUB_DIR = os.path.dirname(HERE)
sys.path.insert(0, HERE)

import inference_sim as sim  # noqa: E402


def test_anchor_kv_accounting() -> None:
    assert sim.KV_BYTES_PER_TOKEN == 131072, f"Expected 128 KiB/tok, got {sim.KV_BYTES_PER_TOKEN}"
    assert 8 * sim.KV_BYTES_PER_TOKEN == 1024 * 1024
    assert sim.BLOCK_TOKENS * sim.KV_BYTES_PER_TOKEN == 2 * 1024 * 1024
    assert 4096 * sim.KV_BYTES_PER_TOKEN == 512 * 1024 * 1024
    print("PASS test_anchor_kv_accounting (128 KiB/tok, 2 MiB/block, 512 MiB/4K)")


def test_paged_allocation_and_cow() -> None:
    cache = sim.PagedKVCache(num_blocks=32, block_size=16, enable_prefix_cache=False)
    spec_a = sim.RequestSpec(req_id=1, arrival_ms=0.0, prompt_tokens=tuple(range(20)), output_len=4)
    parent = sim.SequenceState(spec=spec_a)
    cache.append_tokens(parent, list(spec_a.prompt_tokens))
    assert len(parent.block_table) == 2
    assert cache.used_blocks() == 2

    spec_b = sim.RequestSpec(req_id=2, arrival_ms=0.0, prompt_tokens=tuple(range(20)), output_len=4)
    child = cache.fork_sequence(parent, spec_b)
    assert cache.used_blocks() == 2
    assert cache.blocks[parent.block_table[0]].ref_count == 2
    assert cache.blocks[parent.block_table[1]].ref_count == 2

    # Appending to child triggers Copy-on-Write only on the partially filled tail block
    cache.append_tokens(child, [777])
    assert cache.used_blocks() == 3
    assert parent.block_table[0] == child.block_table[0]
    assert parent.block_table[1] != child.block_table[1]
    assert cache.blocks[parent.block_table[1]].tokens[-1] == 19
    assert cache.blocks[child.block_table[1]].tokens[-1] == 777

    cache.free_sequence(parent)
    cache.free_sequence(child)
    assert cache.used_blocks() == 0
    print("PASS test_paged_allocation_and_cow (zero leak, tail-only CoW fork)")


def test_piecewise_cuda_graph_latency() -> None:
    eager_b1 = sim.step_latency_ms(active_tokens=1, total_kv_blocks=16, use_cuda_graph=False)
    graph_b1 = sim.step_latency_ms(active_tokens=1, total_kv_blocks=16, use_cuda_graph=True)
    speedup = (eager_b1 - graph_b1) / eager_b1
    assert 0.30 <= speedup <= 0.40, f"Unexpected b=1 graph reduction: {speedup:.3f}"
    assert sim.pad_to_graph_bucket(19) == 32
    print(f"PASS test_piecewise_cuda_graph_latency (b=1 {eager_b1:.2f} ms -> {graph_b1:.2f} ms)")


def test_evolutionary_simulation() -> None:
    workload = sim.build_benchmark_workload()
    m1 = sim.simulate_static_contiguous(workload, total_blocks=640, max_seq_len=2048, use_cuda_graph=False)
    m2 = sim.simulate_continuous_engine(workload, total_blocks=640, token_budget=None, enable_prefix_cache=False, use_cuda_graph=False)
    m3 = sim.simulate_continuous_engine(workload, total_blocks=640, token_budget=256, enable_prefix_cache=False, use_cuda_graph=True)
    m4 = sim.simulate_continuous_engine(workload, total_blocks=640, token_budget=256, enable_prefix_cache=True, use_cuda_graph=True)

    assert 0.20 <= m1.avg_kv_utilization <= 0.35
    assert m2.avg_kv_utilization >= 0.95
    assert m2.throughput_tok_s > 3.0 * m1.throughput_tok_s
    assert m3.p99_itl_ms < 0.30 * m2.p99_itl_ms
    assert m3.throughput_tok_s > 1.25 * m2.throughput_tok_s
    assert m4.prefix_hit_tokens == 23 * 384
    assert m4.mean_ttft_ms < 0.25 * m3.mean_ttft_ms
    assert m4.throughput_tok_s > 4.5 * m1.throughput_tok_s
    print(
        f"PASS test_evolutionary_simulation "
        f"(tok/s: {m1.throughput_tok_s:.1f} -> {m2.throughput_tok_s:.1f} -> {m3.throughput_tok_s:.1f} -> {m4.throughput_tok_s:.1f})"
    )


def test_markdown_code_excerpts_match() -> None:
    src = open(os.path.join(HERE, "inference_sim.py"), encoding="utf-8").read()
    src_norm = "\n".join(ln.rstrip() for ln in src.splitlines())
    checked = 0
    for fname in ("content.md", "slides.md"):
        fpath = os.path.join(SUB_DIR, fname)
        if not os.path.isfile(fpath):
            continue
        md = open(fpath, encoding="utf-8").read()
        blocks = re.findall(r"```python\n(.*?)```", md, flags=re.S)
        for idx, blk in enumerate(blocks, 1):
            blk_norm = "\n".join(ln.rstrip() for ln in blk.strip("\n").splitlines())
            assert blk_norm in src_norm, f"{fname} python block #{idx} not verbatim in code/inference_sim.py"
            checked += 1
    print(f"PASS test_markdown_code_excerpts_match ({checked} python blocks verified)")


def cleanup_pycache() -> None:
    pycache = os.path.join(HERE, "__pycache__")
    if os.path.isdir(pycache):
        shutil.rmtree(pycache)


if __name__ == "__main__":
    try:
        test_anchor_kv_accounting()
        test_paged_allocation_and_cow()
        test_piecewise_cuda_graph_latency()
        test_evolutionary_simulation()
        test_markdown_code_excerpts_match()
    finally:
        cleanup_pycache()
