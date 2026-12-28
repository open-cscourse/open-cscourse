"""验证 8.3.5 提示、检索与上下文工程配套代码与正文一致性 python3 test.py"""
from __future__ import annotations

import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import rag_context_eng as eng

ok = True


def report(name: str, cond: bool, detail: str = "") -> None:
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 父子块重叠切分与父块去重回填验证
chunker = eng.ParentChildChunker(parent_words=24, child_words=10, overlap=3)
sec_a = " ".join(f"alpha_{i}" for i in range(24))
sec_b = " ".join(f"beta_{i}" for i in range(20))
cids = chunker.ingest_document("manual_v1", [sec_a, sec_b])
# 相邻子块应保留 3 个重叠词元，且同一父块下的多个命中子块在回填时自动去重为单个父块
c0_words = chunker.children[cids[0]].split()
c1_words = chunker.children[cids[1]].split()
overlap_ok = c0_words[-3:] == c1_words[:3]
expanded = chunker.expand_to_parents([cids[1], cids[0], cids[-1]], max_parents=5)
report(
    "parent_child_chunking",
    len(cids) >= 5 and overlap_ok and len(expanded) == 2 and "alpha_0" in expanded[0],
    f"children={len(cids)} overlap_ok={overlap_ok} unique_parents={len(expanded)}",
)

# 2. BM25 稀疏检索 + 双编码器稠密余弦检索 + RRF 倒数排序融合评测
# 构造同时包含精确型号错误码（稠密向量易混淆）与同义语义改写（零字面词重合）的知识库
kb_docs = {
    "d_err5042": " gateway fault err-5042 on module hx-910b caused by pcie link timeout ",
    "d_err5049": " gateway fault err-5049 on module hx-910a caused by thermal throttle ",
    "d_err5055": " gateway fault err-5055 on module hx-910c caused by voltage droop ",
    "d_oom": " accelerator memory exhaustion happens when kv cache blocks exceed hbm capacity ",
    "d_prefix": " immutable prompt prefix shares physical kv blocks and reduces prefill latency ",
    "d_noise1": " cluster job scheduler assigns cpu cores and local nvme scratch storage ",
    "d_noise2": " relational database writes redo log entries before dirty buffer flush ",
}
# 4 维稠密语义嵌入空间：[硬件故障簇, 显存容量簇, 缓存延迟簇, 存储调度簇]
# 注意：三个硬件错误码在稠密语义空间内高度紧邻，稠密检索难以区分具体编号 err-5042 与 err-5049
kb_vecs = {
    "d_err5042": [0.91, 0.05, 0.02, 0.02],
    "d_err5049": [0.96, 0.03, 0.01, 0.01],
    "d_err5055": [0.94, 0.04, 0.01, 0.01],
    "d_oom": [0.04, 0.95, 0.12, 0.03],
    "d_prefix": [0.02, 0.15, 0.96, 0.04],
    "d_noise1": [0.05, 0.08, 0.05, 0.92],
    "d_noise2": [0.03, 0.04, 0.06, 0.94],
}
hybrid = eng.HybridRetriever(kb_docs, kb_vecs)

# 评测查询集：前两条测精确错误码/型号（BM25 强，稠密易排错第 1 名），后两条测纯同义改写（零词面重合，BM25 漏检，稠密强）
eval_suite = [
    ("troubleshoot err-5042 on hx-910b", [0.93, 0.04, 0.01, 0.01], "d_err5042"),
    ("fix hx-910c err-5055 reset", [0.93, 0.04, 0.01, 0.01], "d_err5055"),
    ("gpu vram runs out under long conversation", [0.05, 0.96, 0.10, 0.02], "d_oom"),
    ("reusing static system instructions lowers ttft", [0.01, 0.12, 0.97, 0.03], "d_prefix"),
]

sparse_r1, dense_r1, hybrid_r1 = 0.0, 0.0, 0.0
sparse_r2, dense_r2, hybrid_r2 = 0.0, 0.0, 0.0
for q_text, q_vec, gold in eval_suite:
    s_res = hybrid.bm25.search(q_text, top_k=2)
    d_res = hybrid.search_dense(q_vec, top_k=2)
    h_res = hybrid.search_hybrid(q_text, q_vec, coarse_k=6, final_k=2, rrf_k=60)
    sparse_r1 += 1.0 if s_res[:1] == [gold] else 0.0
    dense_r1 += 1.0 if d_res[:1] == [gold] else 0.0
    hybrid_r1 += 1.0 if h_res[:1] == [gold] else 0.0
    sparse_r2 += 1.0 if gold in s_res else 0.0
    dense_r2 += 1.0 if gold in d_res else 0.0
    hybrid_r2 += 1.0 if gold in h_res else 0.0

n_q = len(eval_suite)
sparse_r1, dense_r1, hybrid_r1 = sparse_r1 / n_q, dense_r1 / n_q, hybrid_r1 / n_q
sparse_r2, dense_r2, hybrid_r2 = sparse_r2 / n_q, dense_r2 / n_q, hybrid_r2 / n_q
report(
    "bm25_dense_hybrid_rrf",
    hybrid_r1 > sparse_r1 and hybrid_r1 > dense_r1 and hybrid_r2 == 1.0 and hybrid_r2 > sparse_r2 and hybrid_r2 > dense_r2,
    f"R@1(sparse={sparse_r1:.2f},dense={dense_r1:.2f},hybrid={hybrid_r1:.2f}) "
    f"R@2(sparse={sparse_r2:.2f},dense={dense_r2:.2f},hybrid={hybrid_r2:.2f})",
)

# 3. RAG 检索召回与生成忠实度分段解耦诊断验证
m_good_ret_halluc = eng.evaluate_rag_stage_metrics(
    retrieved_ids=["d_err5042", "d_err5049"],
    gold_id="d_err5042",
    answer_claims=["pcie link timeout", "replace optical transceiver immediately"],
    context_texts=[kb_docs["d_err5042"], kb_docs["d_err5049"]],
)
m_miss_ret = eng.evaluate_rag_stage_metrics(
    retrieved_ids=["d_noise1", "d_noise2"],
    gold_id="d_oom",
    answer_claims=["cpu cores"],
    context_texts=[kb_docs["d_noise1"], kb_docs["d_noise2"]],
)
report(
    "rag_decoupled_stage_eval",
    m_good_ret_halluc["recall"] == 1.0
    and m_good_ret_halluc["faithfulness"] == 0.5
    and m_miss_ret["recall"] == 0.0,
    f"case1(recall={m_good_ret_halluc['recall']},faith={m_good_ret_halluc['faithfulness']}) "
    f"case2(recall={m_miss_ret['recall']})",
)

# 4. 前缀键值缓存内存布局模拟：开头放动态时间戳导致链式哈希雪崩 vs 静态前缀置顶高命中
static_sys = [f"sys_{i}" for i in range(256)]  # 256 个静态指令与工具定义词元（16 个块）
bad_cache = eng.PrefixCacheSimulator(block_size=16)
good_cache = eng.PrefixCacheSimulator(block_size=16)

for turn in range(1, 11):
    dyn_tail = [f"ts_{turn}", f"query_{turn}"] + [f"ctx_{turn}_{j}" for j in range(14)]
    # 反面布局：把每轮变化的时间戳放在最前面，破坏第 0 块哈希并级联导致后续所有块失效
    bad_prompt = [f"ts_{turn}"] + static_sys + dyn_tail[1:]
    # 规范布局：不可变静态前缀严格置顶，动态上下文与时间戳置于尾部
    good_prompt = static_sys + dyn_tail
    bad_cache.process_prompt(bad_prompt)
    good_cache.process_prompt(good_prompt)

report(
    "prefix_cache_layout_simulation",
    bad_cache.hit_rate == 0.0 and good_cache.hit_rate > 0.80,
    f"bad_hit_rate={bad_cache.hit_rate:.3f} good_hit_rate={good_cache.hit_rate:.3f}",
)

# 5. 智能体短期工作记忆：大块工具输出外置句柄 + 滑动摘要压缩 + 静态前缀零改动
mem = eng.AgentMemoryManager(
    static_system_prefix="SYSTEM_ROLE_AND_TOOL_SCHEMAS_V1",
    turn_token_budget=30,
    max_inline_chars=60,
)
huge_log = "ERROR_TRACE " + "stack_frame_line " * 30
obs_str = mem.append_tool_observation("run_sql", huge_log)
for step in range(6):
    mem.append_turn("assistant", f"analyzed step {step} intermediate check passed ok")

assembled = mem.assemble_context(["doc_chunk_a"], "summarize root cause")
report(
    "working_memory_offload_and_compaction",
    "handle=art_1" in obs_str
    and mem.artifact_store["art_1"] == huge_log
    and assembled[0] == "SYSTEM_ROLE_AND_TOOL_SCHEMAS_V1"
    and bool(mem.rolling_summary)
    and sum(len(eng.tokenize(t)) for t in mem.recent_turns) <= 30,
    f"artifacts={len(mem.artifact_store)} summary_len={len(mem.rolling_summary)} active_turns={len(mem.recent_turns)}",
)

# 6. 长期记忆：语义与时间指数衰减联合检索 + 结构化语义三元组冲突消解
# 两条情景记忆中 ep_old 语义略近（0.96 vs 0.90）但发生于 100 小时前，ep_recent 发生于 1 小时前
mem.add_episode("ep_old", "legacy cluster port 8080", [0.96, 0.28], timestamp=0.0)
mem.add_episode("ep_recent", "migrated cluster port 9090", [0.90, 0.43], timestamp=99.0)
top_ep = mem.retrieve_episodes([1.0, 0.0], now=100.0, top_k=1, alpha=0.7)

# 语义三元组更新同一 (subject, predicate) 时自动将陈旧版本置为失效
mem.upsert_fact("billing_api", "endpoint_port", "8080", version=1)
mem.upsert_fact("billing_api", "auth_mode", "mtls", version=1)
mem.upsert_fact("billing_api", "endpoint_port", "9090", version=2)
facts = mem.active_facts("billing_api")
report(
    "long_term_memory_decay_and_conflict",
    top_ep == ["ep_recent"] and facts == {"endpoint_port": "9090", "auth_mode": "mtls"},
    f"top_episode={top_ep[0]} active_facts={facts}",
)

# 7. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
srcs = [open(f, encoding="utf-8").read() for f in glob.glob("*.py")]
srcs += [re.sub(r"(\S)[ \t]+#.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md):
        continue
    for blk in re.findall(r"```python\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            report("verbatim_" + os.path.basename(md), False, blk.split("\n")[0])

sys.exit(0 if ok else 1)
