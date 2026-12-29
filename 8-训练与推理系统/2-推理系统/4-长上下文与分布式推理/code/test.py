#!/usr/bin/env python3
"""Verification suite for Section 8.2.4 models, simulators, and doc code blocks."""

from pathlib import Path
import re
import sys

sys.dont_write_bytecode = True

from distributed_inference_sim import (
    KVCacheAwareRouter,
    ParetoPoint,
    compute_block_hashes,
    compute_pareto_frontier,
    eval_decode_point,
    rate_match_pd_ratio,
    simulate_colocated,
    simulate_pd_disagg,
    summarize_slo,
)


def test_pareto_frontier() -> None:
    configs = [
        (16, 1, 1),  # TP16 cross-node RDMA + KV replication
        (8, 1, 2),   # TP8 intra-node NVLink, 2 DP replicas
        (4, 1, 4),   # TP4 intra-node NVLink, 4 DP replicas
        (8, 2, 1),   # TP8 intra-node + PP2 cross-node
        (2, 1, 8),   # TP2 intra-node NVLink, 8 DP replicas
    ]
    batches = [1, 2, 4, 8, 16, 32, 64, 128, 192, 256, 384, 512, 700]
    all_pts = []
    for tp, pp, dp in configs:
        for b in batches:
            pt = eval_decode_point(tp, pp, dp, b, ctx_len=1024)
            if pt is not None:
                all_pts.append(pt)

    frontier = compute_pareto_frontier(all_pts)
    assert len(frontier) >= 5, "Frontier must contain multiple operating points"

    # Low-latency interactive end should be won by intra-node TP8-PP1-DP2
    top_interactive = frontier[0]
    assert top_interactive.config == "TP8-PP1-DP2", f"Unexpected top interactive: {top_interactive}"
    assert top_interactive.tok_s_user > 135.0

    # High-throughput end should be won by TP4-PP1-DP4 over TP8-PP1-DP2 and TP16-PP1-DP1
    top_throughput = frontier[-1]
    assert top_throughput.config == "TP4-PP1-DP4", f"Unexpected top throughput: {top_throughput}"
    assert top_throughput.tok_s_gpu > 2200.0

    # Cross-node TP16 at B=1 must be slower than intra-node TP8 due to RDMA all-reduce
    tp16_b1 = eval_decode_point(16, 1, 1, 1, ctx_len=1024)
    tp8_b1 = eval_decode_point(8, 1, 2, 1, ctx_len=1024)
    assert tp16_b1 is not None and tp8_b1 is not None
    assert tp8_b1.tok_s_user > tp16_b1.tok_s_user
    print(
        f"PASS pareto_frontier: low_lat={top_interactive.config} "
        f"({top_interactive.tok_s_user:.1f} tok/s/user), "
        f"high_tput={top_throughput.config} ({top_throughput.tok_s_gpu:.0f} tok/s/GPU)"
    )


def test_colocated_vs_pd_disaggregation() -> None:
    # Mixed workload over 4 GPUs: steady 1K chat requests interleaved with 12K long prompts
    requests = [(i * 22.0, 12288 if (i % 5 == 2) else 1024, 64) for i in range(50)]
    slo_cfg = {"ttft_slo_ms": 600.0, "itl_slo_ms": 20.0}

    ratio = rate_match_pd_ratio(avg_prompt=3277, avg_output=64, target_decode_batch=16)
    assert 2.4 <= ratio <= 3.1, f"Expected ~3:1 P:D ratio, got {ratio:.2f}"

    coloc_no_chunk = summarize_slo(simulate_colocated(requests, num_gpus=4, chunk_size=None), **slo_cfg)
    coloc_chunked = summarize_slo(simulate_colocated(requests, num_gpus=4, chunk_size=512), **slo_cfg)
    pd_unbalanced = summarize_slo(simulate_pd_disagg(requests, num_p_gpus=2, num_d_gpus=2), **slo_cfg)
    pd_matched = summarize_slo(simulate_pd_disagg(requests, num_p_gpus=3, num_d_gpus=1), **slo_cfg)

    assert coloc_no_chunk["p99_itl_ms"] > 400.0
    assert coloc_chunked["p99_itl_ms"] > 20.0 and coloc_chunked["p95_ttft_ms"] > 700.0
    assert pd_matched["p99_itl_ms"] < 12.0 and pd_matched["p95_ttft_ms"] < 600.0
    assert pd_matched["goodput_ratio"] > 0.95
    assert pd_matched["goodput_ratio"] > pd_unbalanced["goodput_ratio"] > coloc_no_chunk["goodput_ratio"]
    print(
        f"PASS pd_disaggregation: ratio={ratio:.2f}, "
        f"coloc_goodput={coloc_no_chunk['goodput_ratio']:.2f} (P99_ITL={coloc_no_chunk['p99_itl_ms']:.1f} ms), "
        f"chunk512_goodput={coloc_chunked['goodput_ratio']:.2f} (P99_ITL={coloc_chunked['p99_itl_ms']:.1f} ms), "
        f"pd2p2d_goodput={pd_unbalanced['goodput_ratio']:.2f}, "
        f"pd3p1d_goodput={pd_matched['goodput_ratio']:.2f} (P99_ITL={pd_matched['p99_itl_ms']:.1f} ms)"
    )


def test_kv_cache_aware_router() -> None:
    router = KVCacheAwareRouter(num_workers=4, block_size=16, prefill_tok_per_ms=40.0)
    req_tokens = list(range(4000))  # 250 blocks of 16 tokens
    b_hashes = compute_block_hashes(req_tokens, block_size=16)

    # Set up 4 candidate workers:
    # W0: 50% prefix match (125 blocks), moderate queue (1600 tokens) -> miss=2000, total=3600 -> 90 ms
    # W1: 20% prefix match (50 blocks),  medium queue (2400 tokens)   -> miss=3200, total=5600 -> 140 ms
    # W2: 90% prefix match (225 blocks), overloaded queue (7600 toks) -> miss=400,  total=8000 -> 200 ms
    # W3:  0% prefix match (0 blocks),   low queue (1200 tokens)      -> miss=4000, total=5200 -> 130 ms
    match_blocks = [125, 50, 225, 0]
    queues = [1600, 2400, 7600, 1200]
    for wid in range(4):
        router.workers[wid].queued_tokens = queues[wid]
        for bh in b_hashes[: match_blocks[wid]]:
            router.on_cache_event(wid, bh, inserted=True)

    w_load, ttft_load = router.route(req_tokens, policy="min_load")
    w_pref, ttft_pref = router.route(req_tokens, policy="max_prefix")
    w_joint, ttft_joint = router.route(req_tokens, policy="kv_load_aware")

    assert w_load == 3 and abs(ttft_load - 130.0) < 1e-6
    assert w_pref == 2 and abs(ttft_pref - 200.0) < 1e-6
    assert w_joint == 0 and abs(ttft_joint - 90.0) < 1e-6
    assert ttft_joint < ttft_load < ttft_pref

    # Multimodal hash must isolate identical placeholder token IDs from different images
    img_tokens = [101, 1000, 1000, 1000] + [200] * 12
    h_img_a = compute_block_hashes(img_tokens, block_size=16, mm_hashes={1: "sha_cat"})
    h_img_b = compute_block_hashes(img_tokens, block_size=16, mm_hashes={1: "sha_dog"})
    assert h_img_a != h_img_b, "Different multimodal payloads must not share prefix block hash"
    print(
        f"PASS kv_aware_router: joint_ttft={ttft_joint:.1f} ms vs "
        f"min_load={ttft_load:.1f} ms vs max_prefix={ttft_pref:.1f} ms"
    )


def _strip_comments(code: str) -> str:
    lines = []
    for line in code.splitlines():
        cleaned = re.sub(r"\s+#.*$", "", line).rstrip()
        if cleaned.strip().startswith("#"):
            continue
        if cleaned:
            lines.append(cleaned)
    return "\n".join(lines)


def test_markdown_code_blocks_match() -> None:
    base_dir = Path(__file__).resolve().parent.parent
    src_text = (Path(__file__).resolve().parent / "distributed_inference_sim.py").read_text(
        encoding="utf-8"
    )
    src_norm = _strip_comments(src_text)

    checked = 0
    for md_name in ("content.md", "slides.md"):
        md_path = base_dir / md_name
        if not md_path.exists():
            continue
        md_text = md_path.read_text(encoding="utf-8")
        blocks = re.findall(r"```python\n(.*?)```", md_text, flags=re.DOTALL)
        for idx, blk in enumerate(blocks):
            blk_clean = blk.strip()
            assert (
                blk_clean in src_text or _strip_comments(blk_clean) in src_norm
            ), f"Python block #{idx + 1} in {md_name} does not match code/distributed_inference_sim.py"
            checked += 1
    print(f"PASS doc_code_sync: verified {checked} Python code block(s)")


if __name__ == "__main__":
    test_pareto_frontier()
    test_colocated_vs_pd_disaggregation()
    test_kv_cache_aware_router()
    test_markdown_code_blocks_match()
