"""4.3.6 分布式存储教学示意代码（仅依赖 Python 标准库）。

涵盖 GFS 主块租约至少一次原子记录追加、带虚拟节点的一致性哈希环、
Dynamo 无主可调法定人数与提示移交及向量时钟合并、单调配置纪元防脑裂在线分片迁移，
以及 AWS Aurora 存算分离 4/6 写多数派与存储侧按 LSN 按需页面物化。
"""
import bisect
import hashlib
import math


class GFSChunkGroup:
    """模拟 GFS 单个大块在主块租约协调下的至少一次原子记录追加。"""

    def __init__(self, chunk_cap=64, replicas=("CS1", "CS2", "CS3")):
        self.chunk_cap = chunk_cap
        self.primary = replicas[0]
        self.buffers = {r: bytearray() for r in replicas}

    def record_append(self, rec_id, payload, drop_replica=None):
        """由主块分配统一追加偏移；从块部分失败时客户端重试将落入新偏移。"""
        frame = f"{rec_id}|{len(payload)}|".encode() + payload
        if len(frame) > self.chunk_cap // 4:
            raise ValueError("单条追加记录不得超过块容量的四分之一")
        cur_off = len(self.buffers[self.primary])
        if cur_off + len(frame) > self.chunk_cap:
            for buf in self.buffers.values():
                buf.extend(b"\x00" * (self.chunk_cap - cur_off))
            return "RETRY_NEXT_CHUNK", None
        for name, buf in self.buffers.items():
            buf.extend(b"\x00" * max(0, cur_off - len(buf)))
            buf.extend(b"\x00" * len(frame) if name == drop_replica else frame)
        return ("PARTIAL_ERR_RETRY" if drop_replica else "OK"), cur_off

    def scan_dedup(self, replica):
        """模拟应用层读取器跳过零填充损坏区并按记录标识幂等去重。"""
        raw = bytes(self.buffers[replica])
        pos, seen, out = 0, set(), []
        while pos < len(raw):
            if raw[pos] == 0:
                pos += 1
                continue
            sep1 = raw.find(b"|", pos)
            sep2 = raw.find(b"|", sep1 + 1)
            rec_id = raw[pos:sep1].decode()
            size = int(raw[sep1 + 1:sep2].decode())
            body = raw[sep2 + 1:sep2 + 1 + size]
            pos = sep2 + 1 + size
            if rec_id not in seen:
                seen.add(rec_id)
                out.append((rec_id, body))
        return out


def _hash32(text):
    digest = hashlib.md5(text.encode("utf-8")).digest()
    return int.from_bytes(digest[:4], "big")


class ConsistentHashRing:
    """带虚拟节点的一致性哈希环，支持顺时针跳过同物理节点的偏好列表生成。"""

    def __init__(self, vnodes=128):
        self.vnodes = vnodes
        self.ring = []
        self.nodes = set()

    def add_node(self, node):
        self.nodes.add(node)
        for v in range(self.vnodes):
            bisect.insort(self.ring, (_hash32(f"{node}#{v}"), node))

    def remove_node(self, node):
        self.nodes.discard(node)
        self.ring = [item for item in self.ring if item[1] != node]

    def preference_list(self, key, count):
        """从键哈希位置顺时针查找 count 个互不相同的物理存储节点。"""
        if not self.ring:
            return []
        idx = bisect.bisect_left(self.ring, (_hash32(key), ""))
        chosen = []
        for step in range(len(self.ring)):
            _, node = self.ring[(idx + step) % len(self.ring)]
            if node not in chosen:
                chosen.append(node)
                if len(chosen) == min(count, len(self.nodes)):
                    break
        return chosen


def load_cv(counts):
    """计算各物理节点分担键数量的变异系数（标准差除以均值）。"""
    vals = list(counts.values())
    mean = sum(vals) / len(vals)
    var = sum((x - mean) ** 2 for x in vals) / len(vals)
    return math.sqrt(var) / mean


def vc_compare(vc_a, vc_b):
    """比较两个向量时钟的因果偏序关系。"""
    keys = set(vc_a) | set(vc_b)
    a_ge_b = all(vc_a.get(k, 0) >= vc_b.get(k, 0) for k in keys)
    b_ge_a = all(vc_b.get(k, 0) >= vc_a.get(k, 0) for k in keys)
    if a_ge_b and b_ge_a:
        return "EQUAL"
    if a_ge_b:
        return "AFTER"
    if b_ge_a:
        return "BEFORE"
    return "CONCURRENT"


def merge_versions(version_list):
    """剔除已被因果后继覆盖的旧版本，保留互不支配的并发兄弟版本。"""
    survivors = []
    for vc, val in version_list:
        if any(vc_compare(other_vc, vc) in ("AFTER", "EQUAL") for other_vc, _ in survivors):
            continue
        survivors = [
            (o_vc, o_val)
            for o_vc, o_val in survivors
            if vc_compare(vc, o_vc) != "AFTER"
        ]
        survivors.append((dict(vc), val))
    return survivors


class DynamoCluster:
    """模拟 Dynamo 无主法定人数读写、宽松法定人数提示移交与向量时钟并发合并。"""

    def __init__(self, nodes, n=3, r=2, w=2, vnodes=64):
        self.ring = ConsistentHashRing(vnodes=vnodes)
        for node in nodes:
            self.ring.add_node(node)
        self.n, self.r, self.w = n, r, w
        self.alive = set(nodes)
        self.store = {node: {} for node in nodes}
        self.hints = {node: [] for node in nodes}

    def put(self, key, val, writer_id, context_vc=None, sloppy=True):
        """向偏好列表写满 W 份；原主不可达且开启宽松法定人数时顺延并记录提示。"""
        vc = dict(context_vc or {})
        vc[writer_id] = vc.get(writer_id, 0) + 1
        candidates = self.ring.preference_list(key, len(self.store))
        homes, fallbacks = candidates[: self.n], candidates[self.n :]
        acks, missing_homes = [], []
        for node in homes:
            if node in self.alive:
                self._apply_local(node, key, vc, val)
                acks.append(node)
            else:
                missing_homes.append(node)
        if sloppy and len(acks) < self.w:
            for fb in fallbacks:
                if fb in self.alive and missing_homes:
                    target = missing_homes.pop(0)
                    self.hints[fb].append((target, key, dict(vc), val))
                    acks.append(fb)
                    if len(acks) >= self.w:
                        break
        return (len(acks) >= self.w), vc, acks

    def _apply_local(self, node, key, vc, val):
        cur = self.store[node].get(key, [])
        self.store[node][key] = merge_versions(cur + [(vc, val)])

    def handoff_hints(self):
        """故障原主节点恢复后，替补节点异步回传提示副本并清理本地暂存。"""
        delivered = 0
        for fb, items in self.hints.items():
            if fb not in self.alive:
                continue
            remain = []
            for target, key, vc, val in items:
                if target in self.alive:
                    self._apply_local(target, key, vc, val)
                    delivered += 1
                else:
                    remain.append((target, key, vc, val))
            self.hints[fb] = remain
        return delivered

    def get(self, key):
        """向偏好列表收集 R 份响应，合并因果与并发版本并触发机会式读修复。"""
        candidates = self.ring.preference_list(key, len(self.store))
        responders, gathered = [], []
        for node in candidates:
            if node in self.alive:
                responders.append(node)
                gathered.extend(self.store[node].get(key, []))
                if len(responders) >= self.r:
                    break
        if len(responders) < self.r:
            return False, []
        merged = merge_versions(gathered)
        for node in responders:
            self.store[node][key] = [
                (dict(vc), val) for vc, val in merged
            ]
        return True, merged


class ShardGroup:
    """代表一组运行 Raft 共识的强一致数据分片副本组。"""

    def __init__(self, name):
        self.name = name
        self.active_epoch = {}
        self.installed_epoch = {}
        self.data = {}

    def client_put(self, shard_id, req_epoch, key, val):
        """仅当请求携带的配置纪元与本组当前活跃分片纪元精确匹配时才受理写入。"""
        if self.active_epoch.get(shard_id) != req_epoch:
            return "ERR_STALE_EPOCH"
        self.data.setdefault(shard_id, {})[key] = val
        return "OK"


def migrate_shard_atomic(src_group, dst_group, shard_id, new_epoch):
    """通过先冻结源组旧纪元、再幂等安装快照并切换新纪元防止双分片脑裂。"""
    src_group.active_epoch.pop(shard_id, None)
    snapshot = dict(src_group.data.get(shard_id, {}))
    if dst_group.installed_epoch.get(shard_id, -1) < new_epoch:
        dst_group.data[shard_id] = snapshot
        dst_group.installed_epoch[shard_id] = new_epoch
    dst_group.active_epoch[shard_id] = new_epoch
    src_group.data.pop(shard_id, None)
    return len(snapshot)


class AuroraStorageCluster:
    """模拟 Aurora 跨三可用区六副本 4/6 写多数派与存储侧按 LSN 页面物化。"""

    def __init__(self):
        self.nodes = ("AZ1_S1", "AZ1_S2", "AZ2_S3", "AZ2_S4", "AZ3_S5", "AZ3_S6")
        self.vw, self.vr = 4, 3
        self.alive = set(self.nodes)
        self.redo_logs = {n: {} for n in self.nodes}
        self.next_lsn = 1
        self.committed_lsn = 0

    def append_redo(self, page_id, slot, value):
        """计算层仅下推重做日志记录，满 4/6 存储节点落盘即推进持久化提交点。"""
        lsn = self.next_lsn
        self.next_lsn += 1
        acks = 0
        for n in self.nodes:
            if n in self.alive:
                self.redo_logs[n][lsn] = (page_id, slot, value)
                acks += 1
        if acks >= self.vw:
            self.committed_lsn = lsn
            return True, lsn, acks
        return False, lsn, acks

    def gossip_fill_gaps(self):
        """存活存储节点在后台通过对等反熵补齐缺失的历史 LSN 日志段。"""
        merged = {}
        for n in self.alive:
            merged.update(self.redo_logs[n])
        for n in self.alive:
            for lsn, rec in merged.items():
                if lsn <= self.committed_lsn:
                    self.redo_logs[n][lsn] = rec

    def read_page_at_lsn(self, page_id, target_lsn):
        """满足 3/6 读多数派时，在存储侧按序回放重做日志物化指定 LSN 的数据页。"""
        if len(self.alive) < self.vr or target_lsn > self.committed_lsn:
            return False, None
        union_log = {}
        for n in list(self.alive)[: self.vr]:
            union_log.update(self.redo_logs[n])
        page = {}
        for lsn in sorted(k for k in union_log if k <= target_lsn):
            p_id, slot, val = union_log[lsn]
            if p_id == page_id:
                page[slot] = val
        return True, page
