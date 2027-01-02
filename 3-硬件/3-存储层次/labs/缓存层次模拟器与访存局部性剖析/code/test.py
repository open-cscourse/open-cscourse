#!/usr/bin/env python3
"""Comprehensive verification suite for the Cache Hierarchy & Locality Lab.

Runs 8 tests covering:
  1. Address Tag/Set-Index/Offset bit slicing & block reconstruction
  2. LRU vs FIFO vs Random replacement behavior
  3. Write-Back/Write-Allocate dirty eviction vs Write-Through traffic
  4. Hill-Smith 3C miss decomposition & power-of-2 stride conflict elimination
  5. Row-major vs column-major matrix traversal locality & AMAT
  6. Naive vs tiled vs tiled+padded GEMM 3C breakdown & AMAT evolution
  7. Exact multi-level AMAT formula consistency across all benchmark workloads
  8. Verbatim code consistency between cache_sim.py, content.md, and slides.md
"""

from __future__ import annotations

import math
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

import cache_sim as cs


def test_address_bit_slicing() -> None:
    l1_cfg, l2_cfg = cs.default_l1_l2_configs()
    assert l1_cfg.num_lines == 32
    assert l1_cfg.num_sets == 8
    assert l1_cfg.offset_bits == 6
    assert l1_cfg.index_bits == 3

    tag, set_idx, offset = l1_cfg.decode_address(0x100248)
    assert (tag, set_idx, offset) == (0x801, 1, 0x08), (tag, set_idx, offset)
    assert l1_cfg.reconstruct_block_addr(tag, set_idx) == 0x100240

    assert l2_cfg.num_sets == 32
    assert l2_cfg.offset_bits == 6
    assert l2_cfg.index_bits == 5
    l2_tag, l2_set, l2_off = l2_cfg.decode_address(0x100248)
    assert l2_cfg.reconstruct_block_addr(l2_tag, l2_set) == 0x100240
    assert l2_off == 0x08

    # Reject non-power-of-two parameters
    try:
        cs.CacheConfig("bad", capacity_bytes=3000, block_size=64, associativity=4)
    except ValueError:
        pass
    else:
        raise AssertionError("expected ValueError for non-power-of-two capacity")

    print("PASS test_address_bit_slicing (tag=0x801, set=1, offset=0x08 -> 0x100240)")


def test_replacement_policies_lru_fifo_random() -> None:
    # Classic 4-way single-set discrimination: [0, 1, 2, 3, 0, 4, 0]
    # Stride 512 B maps all blocks to Set 0 in 2 KiB 4-way L1D.
    seq = [0, 1, 2, 3, 0, 4, 0]
    lru_lvl = cs.CacheLevel(cs.CacheConfig("L1D", 2048, 64, 4, 4, "lru"))
    fifo_lvl = cs.CacheLevel(cs.CacheConfig("L1D", 2048, 64, 4, 4, "fifo"))

    lru_hits = [lru_lvl.access("R", b * 512)[0] for b in seq]
    fifo_hits = [fifo_lvl.access("R", b * 512)[0] for b in seq]

    # Under LRU, accessing 0 refreshes it so 1 is evicted by 4 -> final 0 is a HIT.
    assert lru_hits == [False, False, False, False, True, False, True], lru_hits
    # Under FIFO, 0 was inserted earliest so 0 is evicted by 4 -> final 0 is a MISS.
    assert fifo_hits == [False, False, False, False, True, False, False], fifo_hits

    # Hot-block + 4 rotating cold blocks in Set 0 (800 accesses)
    hot_trace: list[cs.TraceOp] = []
    for _ in range(100):
        for blk in (1, 2, 3, 4):
            hot_trace.append(("R", 0x0000))
            hot_trace.append(("R", blk * 512))

    rates: dict[str, float] = {}
    for pol in ("lru", "fifo", "random"):
        lv = cs.CacheLevel(cs.CacheConfig("L1D", 2048, 64, 4, 4, pol, seed=7))
        for op, addr in hot_trace:
            lv.access(op, addr)
        rates[pol] = lv.stats.hit_rate

    assert math.isclose(rates["lru"], 399 / 800, abs_tol=1e-9)
    assert math.isclose(rates["fifo"], 300 / 800, abs_tol=1e-9)
    assert math.isclose(rates["random"], 570 / 800, abs_tol=1e-9)
    assert rates["lru"] > rates["fifo"]

    print(
        "PASS test_replacement_policies_lru_fifo_random "
        f"(LRU={rates['lru']*100:.2f}%, FIFO={rates['fifo']*100:.2f}%, Random={rates['random']*100:.2f}%)"
    )


def test_write_back_vs_write_through() -> None:
    # Direct dirty-eviction address verification in Set 1
    cfg = cs.CacheConfig("L1D", 2048, 64, 4, 4, "lru", "write_back")
    lv = cs.CacheLevel(cfg)
    hit, ev, lw = lv.access("W", 0x100248)  # Set 1, block 0x100240, becomes dirty
    assert (hit, ev, lw) == (False, None, False)
    # Fill remaining 3 ways of Set 1 cleanly
    for k in range(1, 4):
        assert lv.access("R", 0x100240 + k * 512) == (False, None, False)
    # 5th block in Set 1 evicts oldest dirty block 0x100240
    hit, ev, lw = lv.access("R", 0x100240 + 4 * 512)
    assert (hit, ev, lw) == (False, 0x100240, False)
    assert lv.stats.writebacks == 1

    # Full GEMM write-traffic comparison on single-level 2 KiB L1D
    trace = list(cs.trace_gemm_tiled(32, tile=8, row_pad_elems=8))
    wb_h = cs.CacheHierarchy([cs.CacheConfig("L1D", 2048, 64, 4, 4, "lru", "write_back")], 100)
    wt_h = cs.CacheHierarchy([cs.CacheConfig("L1D", 2048, 64, 4, 4, "lru", "write_through")], 100)
    wb_res = wb_h.run(trace)
    wt_res = wt_h.run(trace)

    assert wb_res.level_stats["L1D"].writebacks == 204
    assert wt_res.level_stats["L1D"].write_throughs == 4096
    assert wb_res.mem_writes == 204
    assert wt_res.mem_writes == 4096
    assert wb_res.mem_traffic_bytes < wt_res.mem_traffic_bytes

    print(
        "PASS test_write_back_vs_write_through "
        f"(WB={wb_res.mem_writes} writes / {wb_res.mem_traffic_bytes/1024:.1f} KiB vs "
        f"WT={wt_res.mem_writes} writes / {wt_res.mem_traffic_bytes/1024:.1f} KiB)"
    )


def test_three_c_classification_and_stride_padding() -> None:
    l1_cfg, l2_cfg = cs.default_l1_l2_configs()

    # L1-only stride thrash (512 B) vs padded (576 B)
    t_thrash = list(cs.trace_stride_thrash(8, 512, 64))
    t_padded = list(cs.trace_stride_thrash(8, 576, 64))
    r_thrash = cs.ThreeCClassifier(l1_cfg).run(t_thrash)
    r_padded = cs.ThreeCClassifier(l1_cfg).run(t_padded)

    assert r_thrash.compulsory + r_thrash.capacity + r_thrash.conflict == r_thrash.total_misses
    assert (r_thrash.compulsory, r_thrash.capacity, r_thrash.conflict) == (8, 0, 504)
    assert (r_padded.compulsory, r_padded.capacity, r_padded.conflict) == (8, 0, 0)

    # Hardware fix: raising L1 associativity from 4-way to 8-way eliminates 512 B conflict too
    l1_8way = cs.CacheConfig("L1D", 2048, 64, 8, 4, "lru", "write_back")
    r_8way = cs.ThreeCClassifier(l1_8way).run(t_thrash)
    assert (r_8way.compulsory, r_8way.capacity, r_8way.conflict) == (8, 0, 0)

    # L1+L2 dual thrash (2048 B x 10) vs padded (2112 B x 10)
    h_bad = cs.CacheHierarchy([l1_cfg, l2_cfg], 100).run(cs.trace_stride_thrash(10, 2048, 64))
    h_good = cs.CacheHierarchy([l1_cfg, l2_cfg], 100).run(cs.trace_stride_thrash(10, 2112, 64))
    assert math.isclose(h_bad.amat, 116.00, abs_tol=1e-6)
    assert math.isclose(h_good.amat, 5.75, abs_tol=1e-6)
    assert h_bad.amat / h_good.amat > 20.0

    print(
        "PASS test_three_c_classification_and_stride_padding "
        f"(512B conflict=504 -> 576B conflict=0; 2048B AMAT={h_bad.amat:.2f} -> 2112B AMAT={h_good.amat:.2f})"
    )


def test_matrix_traversal_locality() -> None:
    l1_cfg, l2_cfg = cs.default_l1_l2_configs()
    row_tr = list(cs.trace_matrix_traversal(64, 64, order="row"))
    col_tr = list(cs.trace_matrix_traversal(64, 64, order="col"))

    row_res = cs.CacheHierarchy([l1_cfg, l2_cfg], 100).run(row_tr)
    col_res = cs.CacheHierarchy([l1_cfg, l2_cfg], 100).run(col_tr)
    row_3c = cs.ThreeCClassifier(l1_cfg).run(row_tr)
    col_3c = cs.ThreeCClassifier(l1_cfg).run(col_tr)

    assert math.isclose(row_res.level_stats["L1D"].miss_rate, 0.125, abs_tol=1e-9)
    assert math.isclose(col_res.level_stats["L1D"].miss_rate, 1.0, abs_tol=1e-9)
    assert (row_3c.compulsory, row_3c.capacity, row_3c.conflict) == (512, 0, 0)
    assert (col_3c.compulsory, col_3c.capacity, col_3c.conflict) == (512, 3584, 0)
    assert math.isclose(row_res.amat, 18.00, abs_tol=1e-6)
    assert math.isclose(col_res.amat, 116.00, abs_tol=1e-6)
    assert col_res.mem_traffic_bytes == 8 * row_res.mem_traffic_bytes

    print(
        "PASS test_matrix_traversal_locality "
        f"(Row AMAT={row_res.amat:.2f} vs Col AMAT={col_res.amat:.2f}, DRAM 8x reduction)"
    )


def test_gemm_tiling_and_padding_evolution() -> None:
    l1_cfg, l2_cfg = cs.default_l1_l2_configs()
    tr_naive = list(cs.trace_gemm_naive(32))
    tr_tiled = list(cs.trace_gemm_tiled(32, tile=8, row_pad_elems=0))
    tr_pad = list(cs.trace_gemm_tiled(32, tile=8, row_pad_elems=8))

    res_n = cs.CacheHierarchy([l1_cfg, l2_cfg], 100).run(tr_naive)
    res_t = cs.CacheHierarchy([l1_cfg, l2_cfg], 100).run(tr_tiled)
    res_p = cs.CacheHierarchy([l1_cfg, l2_cfg], 100).run(tr_pad)

    c_n = cs.ThreeCClassifier(l1_cfg).run(tr_naive)
    c_t = cs.ThreeCClassifier(l1_cfg).run(tr_tiled)
    c_p = cs.ThreeCClassifier(l1_cfg).run(tr_pad)

    assert (c_n.compulsory, c_n.capacity, c_n.conflict) == (384, 33536, 1088)
    assert (c_t.compulsory, c_t.capacity, c_t.conflict) == (384, 768, 20352)
    assert (c_p.compulsory, c_p.capacity, c_p.conflict) == (384, 768, 84)

    m_n = res_n.level_stats["L1D"].miss_rate
    m_t = res_t.level_stats["L1D"].miss_rate
    m_p = res_p.level_stats["L1D"].miss_rate
    assert m_n > 0.51 and m_t > 0.29 and m_p < 0.017
    assert res_n.amat > res_t.amat > res_p.amat
    assert math.isclose(res_n.amat, 10.78, abs_tol=0.01)
    assert math.isclose(res_t.amat, 8.02, abs_tol=0.01)
    assert math.isclose(res_p.amat, 4.79, abs_tol=0.01)
    assert res_p.level_stats["L1D"].writebacks == 204

    print(
        "PASS test_gemm_tiling_and_padding_evolution "
        f"(L1 miss {m_n*100:.2f}% -> {m_t*100:.2f}% -> {m_p*100:.2f}%; "
        f"AMAT {res_n.amat:.2f} -> {res_t.amat:.2f} -> {res_p.amat:.2f})"
    )


def test_multilevel_amat_formula_consistency() -> None:
    l1_cfg, l2_cfg = cs.default_l1_l2_configs()
    rows = cs.run_benchmark_suite()
    assert len(rows) == 9
    for row in rows:
        m1 = float(row["l1_miss_rate"])
        m2 = float(row["l2_demand_miss_rate"])
        expected_amat = l1_cfg.hit_latency + m1 * (l2_cfg.hit_latency + m2 * 100)
        assert math.isclose(float(row["amat"]), expected_amat, abs_tol=1e-9), (row, expected_amat)
    print(f"PASS test_multilevel_amat_formula_consistency ({len(rows)} workloads exact to 1e-9)")


def test_doc_and_slides_verbatim_code_sync() -> None:
    src = open(os.path.join(HERE, "cache_sim.py"), encoding="utf-8").read()
    lab_dir = os.path.dirname(HERE)
    checked = 0
    for doc_name in ("content.md", "slides.md"):
        doc_path = os.path.join(lab_dir, doc_name)
        assert os.path.exists(doc_path), f"missing {doc_path}"
        md = open(doc_path, encoding="utf-8").read()
        blocks = re.findall(r"```python\n(.*?)```", md, flags=re.S)
        assert blocks, f"no python code blocks found in {doc_name}"
        for idx, blk in enumerate(blocks, 1):
            snippet = blk.rstrip("\n")
            assert snippet in src, f"{doc_name} python block #{idx} is not verbatim in cache_sim.py"
            checked += 1
    print(f"PASS test_doc_and_slides_verbatim_code_sync ({checked} Python snippets verified verbatim)")


def main() -> int:
    tests = [
        test_address_bit_slicing,
        test_replacement_policies_lru_fifo_random,
        test_write_back_vs_write_through,
        test_three_c_classification_and_stride_padding,
        test_matrix_traversal_locality,
        test_gemm_tiling_and_padding_evolution,
        test_multilevel_amat_formula_consistency,
        test_doc_and_slides_verbatim_code_sync,
    ]
    for fn in tests:
        fn()
    print(f"\nALL {len(tests)}/{len(tests)} TESTS PASSED.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
