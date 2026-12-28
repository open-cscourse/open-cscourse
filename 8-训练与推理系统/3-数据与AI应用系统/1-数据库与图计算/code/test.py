"""验证 8.3.1 数据库与图计算配套代码与正文一致性 python3 test.py"""
from __future__ import annotations

import glob
import os
import random
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import db_graph_sim as sim

ok = True


def report(name: str, cond: bool, detail: str = "") -> None:
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 列式存储游程编码（RLE）压缩与压缩态谓词统计
raw_col = ["web"] * 50 + ["code"] * 30 + ["math"] * 20 + ["web"] * 40
runs = sim.rle_encode_column(raw_col)
web_cnt = sim.rle_filter_count(runs, "web")
report(
    "columnar_rle_scan",
    len(runs) == 4 and web_cnt == 90,
    f"raw={len(raw_col)} runs={len(runs)} web_cnt={web_cnt}",
)

# 2. IVF-PQ 近似最近邻检索（桶剪枝 + ADC 查表召回率）与混合元数据过滤对比
rng = random.Random(42)
DIM, N_LISTS, M_SUB, K_SUB = 32, 8, 4, 16
SUB_DIM = DIM // M_SUB
centers = [[rng.uniform(-5.0, 5.0) for _ in range(DIM)] for _ in range(N_LISTS)]
dataset: list[list[float]] = []
for i in range(320):
    base_c = centers[i % N_LISTS]
    dataset.append([v + rng.gauss(0.0, 0.35) for v in base_c])

# 为每个子空间随机抽取 K_SUB 个覆盖各簇的代表码本质心
codebooks: list[list[list[float]]] = []
for m in range(M_SUB):
    sub_samples = [vec[m * SUB_DIM : (m + 1) * SUB_DIM] for vec in dataset]
    codebooks.append(rng.sample(sub_samples, K_SUB))

ivf_pq = sim.IVFPQIndex(centers, codebooks)
for idx, vec in enumerate(dataset):
    ivf_pq.add(idx, vec)

q_vec = [v + rng.gauss(0.0, 0.15) for v in centers[3]]
exact_top5 = sorted(
    range(len(dataset)),
    key=lambda i: sum((a - b) ** 2 for a, b in zip(q_vec, dataset[i])),
)[:5]
ann_top5, cand_cnt = ivf_pq.search(q_vec, top_k=5, nprobe=2)
recall_at_5 = len(set(exact_top5) & set(ann_top5)) / 5.0

# 低选择率（仅 5% 允许访问）下后置过滤召回塌缩 vs 内联过滤完整召回
allow_mask = [(i % 20 == 0) for i in range(len(dataset))]
post_res, inline_res = sim.compare_hybrid_filter(dataset, allow_mask, q_vec, top_k=5)
report(
    "ivfpq_and_hybrid_filter",
    cand_cnt < len(dataset) // 2 and recall_at_5 >= 0.8 and len(post_res) < 5 and len(inline_res) == 5,
    f"scored={cand_cnt}/{len(dataset)} recall@5={recall_at_5:.2f} post={len(post_res)} inline={len(inline_res)}",
)

# 3. Steal/No-Force 缓冲池 + WAL + ARIES 三阶段崩溃恢复与二次崩溃幂等验证
eng = sim.WALStorageEngine()
eng.update("T_init", "P1", "acc_A", 100)
eng.update("T_init", "P2", "acc_B", 200)
eng.commit("T_init")
eng.steal_flush_page("P1")
eng.steal_flush_page("P2")

# T1 与 T2 在检查点时尚未提交；随后 T1 提交但脏页 P1 未刷盘（检验 No-Force Redo），
# T2 未提交但脏页 P2 被 Steal 提前换出落盘（检验 Steal Undo）
eng.update("T1", "P1", "acc_A", 150)
eng.update("T2", "P2", "acc_B", 999)
eng.write_checkpoint(["T1", "T2"])
eng.commit("T1")
eng.steal_flush_page("P2")
# T3 未提交且日志与脏页均停留在易失内存中
eng.update("T3", "P1", "acc_C", 777)

eng.crash()
# 断电瞬间盘面 P1 仍是旧值 100，盘面 P2 已被未提交脏值 999 污染
pre_p1 = eng.disk_pages["P1"]["data"]["acc_A"]  # type: ignore[index]
pre_p2 = eng.disk_pages["P2"]["data"]["acc_B"]  # type: ignore[index]
info1 = eng.recover_aries()
wal_len_after_first = len(eng.disk_wal)
# 再次崩溃并二次运行恢复，CLR 补偿日志保证幂等（不再重复追加 CLR）
eng.crash()
eng.recover_aries()
post_p1 = eng.disk_pages["P1"]["data"]["acc_A"]  # type: ignore[index]
post_p2 = eng.disk_pages["P2"]["data"]["acc_B"]  # type: ignore[index]
has_c = "acc_C" in eng.disk_pages["P1"]["data"]  # type: ignore[operator]
report(
    "wal_aries_idempotent_recovery",
    pre_p1 == 100
    and pre_p2 == 999
    and post_p1 == 150
    and post_p2 == 200
    and not has_c
    and "T1" in info1["winners"]
    and "T2" in info1["losers"]
    and len(eng.disk_wal) == wal_len_after_first,
    f"pre=({pre_p1},{pre_p2}) post=({post_p1},{post_p2}) winners={info1['winners']} losers={info1['losers']}",
)

# 4. LSM-Tree 内存表刷盘、分层归并去重、墓碑回收与布隆过滤器空查剪枝
lsm = sim.SimpleLSMTree(mem_limit=5, fanout=2, bits_per_key=12)
for i in range(40):
    lsm.put(f"k{i:03d}", f"v1_{i}")
for i in range(0, 20):
    lsm.put(f"k{i:03d}", f"v2_{i}")
for i in range(20, 30):
    lsm.delete(f"k{i:03d}")
lsm.flush_memtable()

live_ok = all(lsm.get(f"k{i:03d}") == f"v2_{i}" for i in range(20))
del_ok = all(lsm.get(f"k{i:03d}") is None for i in range(20, 30))
rest_ok = all(lsm.get(f"k{i:03d}") == f"v1_{i}" for i in range(30, 40))

lsm.bloom_skips = 0
lsm.sst_probes = 0
miss_ok = all(lsm.get(f"absent_{i}") is None for i in range(200))
skip_ratio = lsm.bloom_skips / max(1, lsm.bloom_skips + lsm.sst_probes)
wa = lsm.physical_writes / lsm.logical_writes
report(
    "lsm_compaction_and_bloom",
    live_ok and del_ok and rest_ok and miss_ok and skip_ratio > 0.95 and wa > 1.2,
    f"skip_ratio={skip_ratio:.3f} WA={wa:.2f}",
)

# 5. CSR 稀疏图紧凑表示与 BSP 超步 PageRank 概率守恒收敛
edges_pr = [(0, 1), (0, 2), (1, 2), (2, 0), (3, 2)]
csr = sim.CSRGraph.from_edges(4, edges_pr)
ranks = sim.bsp_pagerank(csr, damping=0.85, supersteps=30)
mass = sum(ranks)
report(
    "csr_bsp_pagerank",
    csr.row_ptr == [0, 2, 3, 4, 5]
    and abs(mass - 1.0) < 1e-9
    and ranks[2] > ranks[0] > ranks[1] > ranks[3],
    f"sum={mass:.6f} top_v2={ranks[2]:.4f}",
)

# 6. 幂律超级枢纽图上传统边切分（Edge-Cut）对比贪心顶点切分（Vertex-Cut + GAS）
N_V, P_WORKERS = 1601, 8
hub_edges: list[tuple[int, int]] = []
for leaf in range(1, N_V):
    hub_edges.append((0, leaf))
    hub_edges.append((leaf, 0))
cut_stats = sim.compare_edge_vs_vertex_cut(N_V, hub_edges, P_WORKERS)
report(
    "powerlaw_edge_vs_vertex_cut",
    cut_stats["vertex_cut_msgs"] < cut_stats["edge_cut_msgs"] // 10
    and cut_stats["vertex_cut_max_load"] < cut_stats["edge_cut_max_load"] // 3,
    f"msgs={cut_stats['edge_cut_msgs']}->{cut_stats['vertex_cut_msgs']} "
    f"max_load={cut_stats['edge_cut_max_load']}->{cut_stats['vertex_cut_max_load']}",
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
