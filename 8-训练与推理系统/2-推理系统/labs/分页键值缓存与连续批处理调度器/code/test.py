#!/usr/bin/env python3
"""分页键值缓存与连续批处理调度器自动化验证套件。

覆盖 7 项核心测试：
1. PagedBlockAllocator 分配/释放/防重复释放/LRU 驱逐/逻辑到物理地址映射与零泄漏检查
2. 链式前缀哈希树因果匹配、整块边界保护与写时复制（COW）引用计数隔离
3. 静态批处理 vs 迭代级连续批处理：内部碎片压降（>65% -> <8%）与队头阻塞消除
4. 分块预填充 TPOT p99 尾延迟保护与共享前缀块节省定量验证
5. 紧缩物理块预算下的 LIFO 抢占与无损重算恢复（零丢词元、零块泄漏）
6. 三策略基准仿真确定性与可复现性校验
7. content.md 与 slides.md 所引 Python 代码块及实测关键指标与源码逐字一致性校验
"""

from __future__ import annotations

import os
import re
import sys

CODE_DIR = os.path.dirname(os.path.abspath(__file__))
LAB_DIR = os.path.dirname(CODE_DIR)
if CODE_DIR not in sys.path:
    sys.path.insert(0, CODE_DIR)

from paged_serving_sim import (
    PagedBlockAllocator,
    ServingSimulator,
    generate_mixed_workload,
    run_benchmark,
)


def test_allocator_lifecycle_and_mapping() -> None:
    """测试 1：分页块分配器生命周期、地址映射、异常防呆与 LRU 缓存驱逐。"""
    alloc = PagedBlockAllocator(total_blocks=4, block_size=16, enable_prefix_cache=True)
    assert alloc.available_blocks == 4 and alloc.in_use_blocks == 0

    # 分配 3 个物理块并验证逻辑到物理映射
    table = [alloc.allocate_block() for _ in range(3)]
    assert len(set(table)) == 3
    assert alloc.in_use_blocks == 3 and alloc.available_blocks == 1

    bid, offset = alloc.logical_to_physical(table, 35)
    assert bid == table[2] and offset == 3
    try:
        alloc.logical_to_physical(table, 48)
        raise AssertionError("越界逻辑词元位置应抛出 IndexError")
    except IndexError:
        pass

    # 登记一个满前缀块并释放，验证其进入 LRU 可驱逐缓存池
    toks = tuple(range(100, 116))
    alloc.register_full_block(table[0], "ROOT", toks)
    alloc.free_block(table[0])
    assert table[0] in alloc.evictable_cache
    assert alloc.available_blocks == 2 and alloc.in_use_blocks == 2

    # 耗尽剩余空闲块后触发 LRU 缓存驱逐，再多申请 1 块触发 MemoryError
    b3 = alloc.allocate_block()
    b4 = alloc.allocate_block()
    assert alloc.cache_evictions == 1
    assert alloc.available_blocks == 0 and alloc.in_use_blocks == 4

    try:
        alloc.allocate_block()
        raise AssertionError("物理块耗尽后应抛出 MemoryError")
    except MemoryError:
        pass

    # 释放全部块并验证防重复释放与零泄漏
    for b in (table[1], table[2], b3, b4):
        alloc.free_block(b)
    assert alloc.in_use_blocks == 0 and alloc.available_blocks == 4

    try:
        alloc.free_block(b4)
        raise AssertionError("重复释放已归零物理块应抛出 RuntimeError")
    except RuntimeError:
        pass

    print("PASS test_allocator_lifecycle_and_mapping")


def test_prefix_cache_and_copy_on_write() -> None:
    """测试 2：链式前缀哈希因果匹配、整块边界留尾与 COW 写时复制隔离。"""
    alloc = PagedBlockAllocator(total_blocks=16, block_size=16, enable_prefix_cache=True)

    sys_prefix = [1000 + i for i in range(32)]  # 2 个满块
    req_a_tokens = sys_prefix + [5000 + i for i in range(10)]
    req_b_tokens = sys_prefix + [6000 + i for i in range(10)]
    req_diff_mid = [1000 + i for i in range(16)] + [9999] + sys_prefix[17:] + [7000]

    # 请求 A 首次分配并登记 2 个满前缀块
    table_a = [alloc.allocate_block() for _ in range(3)]
    h0 = alloc.register_full_block(table_a[0], "ROOT", tuple(req_a_tokens[0:16]))
    h1 = alloc.register_full_block(table_a[1], h0, tuple(req_a_tokens[16:32]))
    alloc.blocks[table_a[2]].token_ids = tuple(req_a_tokens[32:42])
    alloc.blocks[table_a[2]].num_filled = 10

    # 请求 B 命中前 2 个共享块，refcount 升至 2
    matched_b, last_h_b = alloc.match_prefix(req_b_tokens)
    assert matched_b == table_a[:2] and last_h_b == h1
    assert alloc.blocks[table_a[0]].refcount == 2
    assert alloc.blocks[table_a[1]].refcount == 2
    assert alloc.prefix_cache_hits == 2 and alloc.prefix_blocks_saved == 2

    # 因果依赖校验：第 2 块首词元变动后，仅命中第 1 块，绝不误匹配后续块
    matched_mid, _ = alloc.match_prefix(req_diff_mid)
    assert matched_mid == [table_a[0]]
    for bid in matched_mid:
        alloc.free_block(bid)

    # 整块倍数边界校验：输入恰好 32 词元时最多匹配 1 块，留出末尾词元算 logits
    matched_exact, _ = alloc.match_prefix(sys_prefix)
    assert len(matched_exact) == 1
    for bid in matched_exact:
        alloc.free_block(bid)

    # 写时复制校验：请求 B 修改共享逻辑块 1，应分配新物理块且不污染请求 A
    table_b = list(matched_b) + [alloc.allocate_block()]
    orig_shared_id = table_b[1]
    new_id, copied = alloc.copy_on_write(table_b, 1)
    assert copied is True and new_id != orig_shared_id
    assert alloc.blocks[orig_shared_id].refcount == 1
    assert alloc.blocks[new_id].refcount == 1
    assert alloc.blocks[new_id].token_ids == alloc.blocks[orig_shared_id].token_ids
    # 修改新块内容，确认请求 A 仍保持原始前缀词元
    alloc.blocks[new_id].token_ids = (42,) * 16
    assert alloc.blocks[table_a[1]].token_ids == tuple(sys_prefix[16:32])

    # 独占块写入校验：refcount == 1 时原地修改并清除旧哈希，不触发拷贝
    same_id, copied_again = alloc.copy_on_write(table_a, 1)
    assert copied_again is False and same_id == orig_shared_id
    assert alloc.blocks[same_id].block_hash is None

    for bid in table_a + table_b:
        alloc.free_block(bid)
    assert alloc.in_use_blocks == 0 and alloc.available_blocks == 16
    print("PASS test_prefix_cache_and_copy_on_write")


def test_static_vs_continuous_fragmentation_and_hol() -> None:
    """测试 3：静态批处理 vs 连续分页批处理的显存碎片与队头阻塞定量对比。"""
    results = run_benchmark()
    s1 = results["static_contiguous"]
    s2 = results["continuous_paged"]

    assert s1.completed_requests == 48 and s2.completed_requests == 48
    assert s1.total_generated_tokens == s2.total_generated_tokens == 3425
    assert s1.leaked_blocks == 0 and s2.leaked_blocks == 0

    # 内部碎片从 >65% 压降至 <8%
    assert s1.kv_waste_ratio > 0.65, f"静态浪费率偏低: {s1.kv_waste_ratio}"
    assert s2.kv_waste_ratio < 0.08, f"分页浪费率偏高: {s2.kv_waste_ratio}"

    # 消除队头阻塞与释放并发度带来显著吞吐与 TTFT 收益
    assert s2.gen_throughput_tok_s > s1.gen_throughput_tok_s * 1.7
    assert s2.ttft_p50_ms < s1.ttft_p50_ms * 0.2
    print(
        f"PASS test_static_vs_continuous_fragmentation_and_hol "
        f"(waste {s1.kv_waste_ratio*100:.2f}% -> {s2.kv_waste_ratio*100:.2f}%, "
        f"gen {s1.gen_throughput_tok_s:.1f} -> {s2.gen_throughput_tok_s:.1f} tok/s)"
    )


def test_chunked_prefill_tpot_and_prefix_savings() -> None:
    """测试 4：分块预填充 TPOT p99 尾延迟保护与前缀共享显存/计算收益。"""
    results = run_benchmark()
    s1 = results["static_contiguous"]
    s2 = results["continuous_paged"]
    s3 = results["paged_prefix_chunked"]

    assert s3.completed_requests == 48
    assert s3.total_generated_tokens == 3425
    assert s3.leaked_blocks == 0
    assert s3.kv_waste_ratio < 0.08

    # 前缀缓存命中 488 块（跳过 7808 词元），峰值物理块明显低于非共享方案且零抢占
    assert s3.prefix_cache_hits == 488
    assert s3.prefix_blocks_saved == 488
    assert s3.prefix_tokens_skipped == 7808
    assert s3.peak_physical_blocks < s2.peak_physical_blocks
    assert s3.total_preemptions == 0

    # 分块预填充将 TPOT p99 压降超 75%（实际 223.7 -> 36.7 ms，降幅 83.6%）
    tpot_reduction = 1.0 - (s3.tpot_p99_ms / s2.tpot_p99_ms)
    assert tpot_reduction > 0.75, f"TPOT p99 降幅不足: {tpot_reduction:.2%}"
    assert s3.tpot_p99_ms < 45.0

    # 综合吞吐超越策略 2 且达到静态批处理的 2 倍以上
    assert s3.gen_throughput_tok_s > s2.gen_throughput_tok_s
    assert s3.gen_throughput_tok_s > s1.gen_throughput_tok_s * 2.1
    assert s3.ttft_p50_ms < s2.ttft_p50_ms
    print(
        f"PASS test_chunked_prefill_tpot_and_prefix_savings "
        f"(TPOT p99 {s2.tpot_p99_ms:.1f} -> {s3.tpot_p99_ms:.1f} ms, "
        f"hits={s3.prefix_cache_hits}, peak={s3.peak_physical_blocks})"
    )


def test_preemption_and_lossless_recovery() -> None:
    """测试 5：极紧物理块预算下的抢占与无损重算恢复验证。"""
    workload = generate_mixed_workload(num_requests=24, seed=42)
    expected_gen = sum(r.output_len for r in workload)
    tight_sim = ServingSimulator(
        total_blocks=280,
        block_size=16,
        max_seq_len=2048,
        max_batch_size=12,
        token_budget=192,
    )
    for policy in ("continuous_paged", "paged_prefix_chunked"):
        m = tight_sim.run(workload, policy)
        assert m.completed_requests == 24, f"{policy} 丢失请求"
        assert m.total_generated_tokens == expected_gen, f"{policy} 词元数不守恒"
        assert m.total_preemptions > 0, f"{policy} 在紧显存下未触发抢占"
        assert m.peak_physical_blocks <= 280
        assert m.leaked_blocks == 0, f"{policy} 存在块泄漏: {m.leaked_blocks}"

    print(
        f"PASS test_preemption_and_lossless_recovery "
        f"(24 reqs, {expected_gen} gen tokens conserved, 0 leaked blocks)"
    )


def test_benchmark_reproducibility_and_determinism() -> None:
    """测试 6：三策略基准仿真的确定性与完全可复现性。"""
    r1 = run_benchmark()
    r2 = run_benchmark()
    assert r1 == r2, "两次确定性仿真结果不一致"
    print("PASS test_benchmark_reproducibility_and_determinism")


def test_docs_code_verbatim_consistency() -> None:
    """测试 7：校验 content.md 与 slides.md 所引 Python 代码与源码逐字一致。"""
    src_path = os.path.join(CODE_DIR, "paged_serving_sim.py")
    src = open(src_path, encoding="utf-8").read()

    checked_blocks = 0
    for doc_name in ("content.md", "slides.md"):
        doc_path = os.path.join(LAB_DIR, doc_name)
        assert os.path.exists(doc_path), f"缺少文档文件: {doc_name}"
        text = open(doc_path, encoding="utf-8").read()
        py_blocks = re.findall(r"```python\n(.*?)```", text, flags=re.S)
        assert len(py_blocks) >= 3, f"{doc_name} 引用的 Python 代码块不足"
        for idx, blk in enumerate(py_blocks):
            snippet = blk.rstrip("\n")
            assert snippet in src, (
                f"{doc_name} 第 {idx + 1} 段 Python 代码未与 paged_serving_sim.py 逐字一致"
            )
            checked_blocks += 1

    # 同步核对实测核心指标数值出现在文档与幻灯片中
    res = run_benchmark()
    key_numbers = [
        f"{res['static_contiguous'].kv_waste_ratio * 100:.2f}%",
        f"{res['paged_prefix_chunked'].kv_waste_ratio * 100:.2f}%",
        f"{res['paged_prefix_chunked'].gen_throughput_tok_s:.1f}",
        f"{res['continuous_paged'].tpot_p99_ms:.1f}",
        f"{res['paged_prefix_chunked'].tpot_p99_ms:.1f}",
        str(res["paged_prefix_chunked"].prefix_cache_hits),
    ]
    for doc_name in ("content.md", "slides.md"):
        text = open(os.path.join(LAB_DIR, doc_name), encoding="utf-8").read()
        for num_s in key_numbers:
            assert num_s in text, f"{doc_name} 缺少实测关键指标值: {num_s}"

    print(
        f"PASS test_docs_code_verbatim_consistency "
        f"({checked_blocks} Python blocks & {len(key_numbers)} metrics verified)"
    )


def main() -> int:
    tests = [
        test_allocator_lifecycle_and_mapping,
        test_prefix_cache_and_copy_on_write,
        test_static_vs_continuous_fragmentation_and_hol,
        test_chunked_prefill_tpot_and_prefix_savings,
        test_preemption_and_lossless_recovery,
        test_benchmark_reproducibility_and_determinism,
        test_docs_code_verbatim_consistency,
    ]
    for fn in tests:
        fn()
    print(f"ALL {len(tests)} TESTS PASSED")
    return 0


if __name__ == "__main__":
    sys.exit(main())
