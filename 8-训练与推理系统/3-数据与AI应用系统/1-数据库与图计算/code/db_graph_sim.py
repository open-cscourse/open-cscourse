"""8.3.1 数据库与图计算教学示意代码（纯 Python 标准库实现）。"""
from __future__ import annotations

import hashlib
import math
from dataclasses import dataclass, field


def rle_encode_column(values: list[str]) -> list[tuple[str, int]]:
    """对列式存储中的连续重复属性列执行游程编码压缩。"""
    if not values:
        return []
    runs: list[tuple[str, int]] = []
    cur_val, count = values[0], 1
    for v in values[1:]:
        if v == cur_val:
            count += 1
        else:
            runs.append((cur_val, count))
            cur_val, count = v, 1
    runs.append((cur_val, count))
    return runs


def rle_filter_count(runs: list[tuple[str, int]], target: str) -> int:
    """直接在游程编码压缩态上统计满足等值谓词的行数而无需解压整列。"""
    return sum(cnt for val, cnt in runs if val == target)


def _sq_l2(a: list[float], b: list[float]) -> float:
    return sum((x - y) * (x - y) for x, y in zip(a, b))


class IVFPQIndex:
    """简化的倒排文件乘积量化（IVF-PQ）近似最近邻向量索引模拟器。"""

    def __init__(
        self,
        coarse_centroids: list[list[float]],
        codebooks: list[list[list[float]]],
    ) -> None:
        self.coarse = coarse_centroids
        self.codebooks = codebooks
        self.m_sub = len(codebooks)
        self.sub_dim = len(codebooks[0][0])
        self.buckets: dict[int, list[tuple[int, tuple[int, ...]]]] = {
            i: [] for i in range(len(coarse_centroids))
        }

    def add(self, vec_id: int, vec: list[float]) -> None:
        """将向量归入最近粗聚类桶，并按正交子空间量化为紧凑码本编号。"""
        b_id = min(range(len(self.coarse)), key=lambda i: _sq_l2(vec, self.coarse[i]))
        codes: list[int] = []
        for m in range(self.m_sub):
            sub = vec[m * self.sub_dim : (m + 1) * self.sub_dim]
            c_id = min(
                range(len(self.codebooks[m])),
                key=lambda c: _sq_l2(sub, self.codebooks[m][c]),
            )
            codes.append(c_id)
        self.buckets[b_id].append((vec_id, tuple(codes)))

    def search(self, query: list[float], top_k: int, nprobe: int) -> tuple[list[int], int]:
        """仅探测最近 nprobe 个桶，并用非对称距离查表（ADC）估算近似最近邻。"""
        probed = sorted(
            range(len(self.coarse)), key=lambda i: _sq_l2(query, self.coarse[i])
        )[:nprobe]
        adc_table = [
            [
                _sq_l2(query[m * self.sub_dim : (m + 1) * self.sub_dim], cent)
                for cent in self.codebooks[m]
            ]
            for m in range(self.m_sub)
        ]
        scored: list[tuple[float, int]] = []
        for b_id in probed:
            for vec_id, codes in self.buckets[b_id]:
                approx_d = sum(adc_table[m][codes[m]] for m in range(self.m_sub))
                scored.append((approx_d, vec_id))
        scored.sort(key=lambda item: item[0])
        return [vid for _, vid in scored[:top_k]], len(scored)


def compare_hybrid_filter(
    vectors: list[list[float]],
    allow_mask: list[bool],
    query: list[float],
    top_k: int,
) -> tuple[list[int], list[int]]:
    """对比低选择率元数据条件下的朴素后置过滤与内联融合过滤检索结果。"""
    ranked_all = sorted(range(len(vectors)), key=lambda i: _sq_l2(query, vectors[i]))
    post_filtered = [i for i in ranked_all[:top_k] if allow_mask[i]]
    inline_filtered = [i for i in ranked_all if allow_mask[i]][:top_k]
    return post_filtered, inline_filtered


class WALStorageEngine:
    """遵循 Steal/No-Force 策略与 ARIES 三阶段崩溃恢复协议的存储引擎模拟器。"""

    def __init__(self) -> None:
        self.next_lsn: int = 1
        self.disk_pages: dict[str, dict[str, object]] = {}
        self.buffer_pool: dict[str, dict[str, object]] = {}
        self.wal_buffer: list[dict[str, object]] = []
        self.disk_wal: list[dict[str, object]] = []
        self.checkpoint_idx: int = 0

    def _get_buf_page(self, page_id: str) -> dict[str, object]:
        if page_id not in self.buffer_pool:
            disk_p = self.disk_pages.get(page_id, {"lsn": 0, "data": {}})
            self.buffer_pool[page_id] = {
                "lsn": int(disk_p["lsn"]),
                "data": dict(disk_p["data"]),  # type: ignore[arg-type]
                "dirty": False,
            }
        return self.buffer_pool[page_id]

    def flush_wal_up_to(self, target_lsn: int) -> None:
        """将日志缓冲区中序号不超过 target_lsn 的日志记录顺序刷入持久磁盘。"""
        remain: list[dict[str, object]] = []
        for rec in self.wal_buffer:
            if int(rec["lsn"]) <= target_lsn:  # type: ignore[arg-type]
                self.disk_wal.append(rec)
            else:
                remain.append(rec)
        self.wal_buffer = remain

    def update(self, txid: str, page_id: str, key: str, new_val: int) -> int:
        """在缓冲池修改数据页并先追加含前像与后像的内存 WAL 记录。"""
        page = self._get_buf_page(page_id)
        data: dict[str, int] = page["data"]  # type: ignore[assignment]
        old_val = data.get(key)
        lsn = self.next_lsn
        self.next_lsn += 1
        self.wal_buffer.append({
            "lsn": lsn, "type": "UPDATE", "txid": txid,
            "page": page_id, "key": key, "old": old_val, "new": new_val,
        })
        data[key] = new_val
        page["lsn"] = lsn
        page["dirty"] = True
        return lsn

    def steal_flush_page(self, page_id: str) -> None:
        """Steal 策略淘汰未提交脏页落盘前，必须先将关联 Undo 日志刷入磁盘。"""
        page = self.buffer_pool[page_id]
        if page["dirty"]:
            self.flush_wal_up_to(int(page["lsn"]))  # type: ignore[arg-type]
            self.disk_pages[page_id] = {
                "lsn": int(page["lsn"]),  # type: ignore[arg-type]
                "data": dict(page["data"]),  # type: ignore[arg-type]
            }
            page["dirty"] = False

    def commit(self, txid: str) -> int:
        """No-Force 策略提交时免刷脏数据页，仅将 COMMIT 日志强制刷入磁盘。"""
        lsn = self.next_lsn
        self.next_lsn += 1
        self.wal_buffer.append({"lsn": lsn, "type": "COMMIT", "txid": txid})
        self.flush_wal_up_to(lsn)
        return lsn

    def write_checkpoint(self, active_txns: list[str]) -> int:
        """写入记录当前活跃事务表的检查点日志并标记恢复扫描锚点。"""
        lsn = self.next_lsn
        self.next_lsn += 1
        self.wal_buffer.append({
            "lsn": lsn, "type": "CHECKPOINT", "att": list(active_txns),
        })
        self.flush_wal_up_to(lsn)
        self.checkpoint_idx = len(self.disk_wal) - 1
        return lsn

    def crash(self) -> None:
        """模拟突然断电，清空易失性内存缓冲池与尚未落盘的尾部日志缓冲。"""
        self.buffer_pool.clear()
        self.wal_buffer.clear()

    def recover_aries(self) -> dict[str, set[str]]:
        """执行 ARIES 分析、重做历史与带补偿日志撤销三阶段幂等崩溃恢复。"""
        winners: set[str] = set()
        losers: set[str] = set()
        if self.disk_wal and self.disk_wal[self.checkpoint_idx]["type"] == "CHECKPOINT":
            losers.update(self.disk_wal[self.checkpoint_idx]["att"])  # type: ignore[arg-type]
        for rec in self.disk_wal[self.checkpoint_idx :]:
            tx = str(rec.get("txid", ""))
            if rec["type"] == "UPDATE" and tx not in winners:
                losers.add(tx)
            elif rec["type"] == "COMMIT":
                losers.discard(tx)
                winners.add(tx)
        for rec in self.disk_wal:
            if rec["type"] in ("UPDATE", "CLR"):
                pid = str(rec["page"])
                dpage = self.disk_pages.setdefault(pid, {"lsn": 0, "data": {}})
                if int(dpage["lsn"]) < int(rec["lsn"]):  # type: ignore[arg-type]
                    val = rec["new"] if rec["type"] == "UPDATE" else rec["undo_val"]
                    p_data: dict[str, int] = dpage["data"]  # type: ignore[assignment]
                    if val is None:
                        p_data.pop(str(rec["key"]), None)
                    else:
                        p_data[str(rec["key"])] = int(val)  # type: ignore[arg-type]
                    dpage["lsn"] = int(rec["lsn"])  # type: ignore[arg-type]
        compensated = {
            int(r["undo_target"])  # type: ignore[arg-type]
            for r in self.disk_wal
            if r["type"] == "CLR"
        }
        for rec in reversed(list(self.disk_wal)):
            if (
                rec["type"] == "UPDATE"
                and str(rec["txid"]) in losers
                and int(rec["lsn"]) not in compensated  # type: ignore[arg-type]
            ):
                clr_lsn = self.next_lsn
                self.next_lsn += 1
                pid, key, old_v = str(rec["page"]), str(rec["key"]), rec["old"]
                p_data = self.disk_pages[pid]["data"]  # type: ignore[assignment]
                if old_v is None:
                    p_data.pop(key, None)
                else:
                    p_data[key] = int(old_v)  # type: ignore[arg-type]
                self.disk_pages[pid]["lsn"] = clr_lsn
                self.disk_wal.append({
                    "lsn": clr_lsn, "type": "CLR", "txid": rec["txid"],
                    "page": pid, "key": key, "undo_val": old_v,
                    "undo_target": rec["lsn"],
                })
        return {"winners": winners, "losers": losers}


class BloomFilter:
    """用于剪枝 LSM-Tree 不可变 SSTable 空查读放大的位数组布隆过滤器。"""

    def __init__(self, num_bits: int, num_hashes: int = 7) -> None:
        self.num_bits = max(8, num_bits)
        self.num_hashes = num_hashes
        self.bits = bytearray((self.num_bits + 7) // 8)

    def _positions(self, key: str) -> list[int]:
        digest = hashlib.sha256(key.encode("utf-8")).digest()
        h1 = int.from_bytes(digest[:8], "little")
        h2 = int.from_bytes(digest[8:16], "little") | 1
        return [(h1 + i * h2) % self.num_bits for i in range(self.num_hashes)]

    def add(self, key: str) -> None:
        for pos in self._positions(key):
            self.bits[pos >> 3] |= 1 << (pos & 7)

    def might_contain(self, key: str) -> bool:
        return all(self.bits[pos >> 3] & (1 << (pos & 7)) for pos in self._positions(key))


@dataclass
class SSTable:
    """不可变有序字符串表（SSTable），附带内存布隆过滤器与有序键值数组。"""

    level: int
    seq_no: int
    entries: list[tuple[str, str | None]]
    bloom: BloomFilter

    @classmethod
    def build(
        cls,
        level: int,
        seq_no: int,
        items: list[tuple[str, str | None]],
        bits_per_key: int = 10,
    ) -> SSTable:
        bf = BloomFilter(max(16, len(items) * bits_per_key))
        for k, _ in items:
            bf.add(k)
        return cls(level=level, seq_no=seq_no, entries=items, bloom=bf)


class SimpleLSMTree:
    """支持内存有序表刷盘、分层归并压缩与布隆过滤器剪枝的 LSM-Tree 模拟器。"""

    def __init__(self, mem_limit: int = 4, fanout: int = 2, bits_per_key: int = 10) -> None:
        self.mem_limit = mem_limit
        self.fanout = fanout
        self.bits_per_key = bits_per_key
        self.memtable: dict[str, str | None] = {}
        self.levels: list[list[SSTable]] = [[], [], []]
        self.seq_counter: int = 0
        self.logical_writes: int = 0
        self.physical_writes: int = 0
        self.bloom_skips: int = 0
        self.sst_probes: int = 0

    def put(self, key: str, value: str | None) -> None:
        """写入或写入删除墓碑（value=None），满阈值时冻结刷盘并触发后台压缩。"""
        self.memtable[key] = value
        self.logical_writes += 1
        if len(self.memtable) >= self.mem_limit:
            self.flush_memtable()

    def delete(self, key: str) -> None:
        self.put(key, None)

    def flush_memtable(self) -> None:
        if not self.memtable:
            return
        self.seq_counter += 1
        sorted_items = sorted(self.memtable.items(), key=lambda kv: kv[0])
        self.memtable.clear()
        sst = SSTable.build(0, self.seq_counter, sorted_items, self.bits_per_key)
        self.levels[0].append(sst)
        self.physical_writes += len(sorted_items)
        for lvl in range(len(self.levels) - 1):
            cap = self.fanout ** (lvl + 1)
            if len(self.levels[lvl]) >= cap:
                self._compact_level(lvl)

    def _compact_level(self, lvl: int) -> None:
        """将第 lvl 层与第 lvl+1 层归并去重，保留各键最新版本并在最底层清理墓碑。"""
        merged: dict[str, tuple[int, str | None]] = {}
        for tbl in self.levels[lvl + 1] + self.levels[lvl]:
            for k, v in tbl.entries:
                prev = merged.get(k)
                if prev is None or tbl.seq_no >= prev[0]:
                    merged[k] = (tbl.seq_no, v)
        self.levels[lvl].clear()
        self.levels[lvl + 1].clear()
        is_bottom = (lvl + 1) == (len(self.levels) - 1)
        out_items = [
            (k, val)
            for k, (_, val) in sorted(merged.items())
            if not (is_bottom and val is None)
        ]
        if out_items:
            self.seq_counter += 1
            sst = SSTable.build(lvl + 1, self.seq_counter, out_items, self.bits_per_key)
            self.levels[lvl + 1].append(sst)
            self.physical_writes += len(out_items)

    def get(self, key: str) -> str | None:
        """由新到旧依次探测 MemTable 与各层 SSTable，借布隆过滤器跳过不含目标键的文件。"""
        if key in self.memtable:
            return self.memtable[key]
        for lvl_tables in self.levels:
            for tbl in reversed(lvl_tables):
                if not tbl.bloom.might_contain(key):
                    self.bloom_skips += 1
                    continue
                self.sst_probes += 1
                lo, hi = 0, len(tbl.entries) - 1
                while lo <= hi:
                    mid = (lo + hi) // 2
                    mk, mv = tbl.entries[mid]
                    if mk == key:
                        return mv
                    if mk < key:
                        lo = mid + 1
                    else:
                        hi = mid - 1
        return None


@dataclass
class CSRGraph:
    """采用压缩稀疏行（CSR）双数组紧凑存储静态有向稀疏图。"""

    num_vertices: int
    row_ptr: list[int]
    col_idx: list[int]
    out_deg: list[int] = field(default_factory=list)

    @classmethod
    def from_edges(cls, num_vertices: int, edges: list[tuple[int, int]]) -> CSRGraph:
        adj: list[list[int]] = [[] for _ in range(num_vertices)]
        for u, v in edges:
            adj[u].append(v)
        row_ptr = [0]
        col_idx: list[int] = []
        out_deg: list[int] = []
        for nbrs in adj:
            nbrs.sort()
            col_idx.extend(nbrs)
            out_deg.append(len(nbrs))
            row_ptr.append(len(col_idx))
        return cls(num_vertices, row_ptr, col_idx, out_deg)


def bsp_pagerank(graph: CSRGraph, damping: float = 0.85, supersteps: int = 25) -> list[float]:
    """在 CSR 图上按 BSP 超步模型执行带本地消息预合并的迭代 PageRank 计算。"""
    n = graph.num_vertices
    ranks = [1.0 / n] * n
    base = (1.0 - damping) / n
    for _ in range(supersteps):
        inbox = [0.0] * n
        dangling_mass = 0.0
        for u in range(n):
            deg = graph.out_deg[u]
            if deg == 0:
                dangling_mass += ranks[u]
                continue
            share = ranks[u] / deg
            for idx in range(graph.row_ptr[u], graph.row_ptr[u + 1]):
                inbox[graph.col_idx[idx]] += share
        dangling_share = damping * dangling_mass / n
        ranks = [base + dangling_share + damping * msg for msg in inbox]
    return ranks


def compare_edge_vs_vertex_cut(
    num_vertices: int,
    edges: list[tuple[int, int]],
    num_parts: int,
) -> dict[str, int]:
    """对比幂律图在传统边切分与度感知顶点切分 GAS 下的跨机消息数与单机边负载峰值。"""
    edge_cut_msgs = 0
    ec_worker_edges = [0] * num_parts
    deg = [0] * num_vertices
    for u, v in edges:
        deg[u] += 1
        deg[v] += 1
        pu, pv = u % num_parts, v % num_parts
        ec_worker_edges[pu] += 1
        if pu != pv:
            edge_cut_msgs += 1

    vc_worker_edges = [0] * num_parts
    mirrors: list[set[int]] = [set() for _ in range(num_vertices)]
    for u, v in edges:
        # 度感知顶点切分将边派往度数较低端点的归属节点，仅令高阶枢纽跨机生成镜像
        low_v = u if (deg[u], u) <= (deg[v], v) else v
        best_p = low_v % num_parts
        vc_worker_edges[best_p] += 1
        mirrors[u].add(best_p)
        mirrors[v].add(best_p)
    # GAS 每轮迭代中，每个非主镜像仅发 1 条 Gather 累加并收 1 条 Apply 状态更新
    gas_mirror_msgs = sum(2 * max(0, len(ms) - 1) for ms in mirrors)
    return {
        "edge_cut_msgs": edge_cut_msgs,
        "edge_cut_max_load": max(ec_worker_edges),
        "vertex_cut_msgs": gas_mirror_msgs,
        "vertex_cut_max_load": max(vc_worker_edges),
    }
