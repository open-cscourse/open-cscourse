"""4.3.9 对等系统与分布式操作系统教学示意代码（纯标准库实现）。

包含五个核心机制模块，依次为流行病反熵推拉收敛模拟与 Bayou 乐观复制合并、
Chord 结构化 DHT 指状表路由与环稳定化协议及 Kademlia 异或距离选路、
Merkle 哈希树增量状态比对与 BitTorrent 稀缺优先选块及一报还一报畅通激励、
惰性释放一致性分布式共享内存的多写者孪生页与差异合并，
以及 Plan 9 进程级私有命名空间绑定与联合目录挂载隔离。
"""
import hashlib
import random


# =====================================================================
# 1. 弱连接复制、反熵推拉收敛与 Bayou 应用级冲突合并
# =====================================================================
def anti_entropy_theory_trace(num_nodes, rounds, mode="push-pull"):
    """按均匀随机配对模型递推单源更新后各轮剩余未感染节点比例 s_t。"""
    s = 1.0 - 1.0 / num_nodes
    trace = [s]
    for _ in range(rounds):
        push_stay = (1.0 - 1.0 / num_nodes) ** (num_nodes * (1.0 - s))
        if mode == "push":
            s = s * push_stay
        elif mode == "pull":
            s = s * s
        elif mode == "push-pull":
            s = (s * s) * push_stay
        else:
            raise ValueError("未知反熵模式")
        trace.append(s)
    return trace


def simulate_anti_entropy_rounds(num_nodes=256, mode="push-pull", seed=42):
    """离散随机模拟单源新版本经周期反熵覆盖全网全部节点所需的轮数。"""
    rng = random.Random(seed)
    infected = [False] * num_nodes
    infected[0] = True
    rounds = 0
    while not all(infected) and rounds < 200:
        rounds += 1
        nxt = list(infected)
        for u in range(num_nodes):
            v = rng.randrange(num_nodes - 1)
            if v >= u:
                v += 1
            if mode in ("push", "push-pull") and infected[u]:
                nxt[v] = True
            if mode in ("pull", "push-pull") and (not infected[u]) and infected[v]:
                nxt[u] = True
        infected = nxt
    return rounds


class BayouReplica:
    """Bayou 弱连接乐观复制副本，区分已提交前缀与暂定写日志并支持依赖检查合并。"""

    def __init__(self, replica_id, is_primary=False):
        self.replica_id = replica_id
        self.is_primary = is_primary
        self.logical_clock = 0
        self.next_csn = 1
        self.committed_log = []
        self.tentative_log = []
        self.seen_ids = set()
        self.calendar = {}

    def _apply_entry(self, entry):
        _, _, room, desired_slot, fallback_slot, user = entry
        if self.calendar.get((room, desired_slot)) is None:
            self.calendar[(room, desired_slot)] = user
        elif fallback_slot and self.calendar.get((room, fallback_slot)) is None:
            self.calendar[(room, fallback_slot)] = user

    def rebuild_state(self):
        """回滚暂定视图，先按提交序号重放已提交日志，再按逻辑时间戳序重放暂定日志。"""
        self.calendar.clear()
        self.committed_log.sort(key=lambda e: e[0])
        self.tentative_log.sort(key=lambda e: (e[1][0], e[1][1]))
        for _, entry in self.committed_log:
            self._apply_entry(entry)
        if self.is_primary and self.tentative_log:
            for entry in self.tentative_log:
                csn = self.next_csn
                self.next_csn += 1
                self.committed_log.append((csn, entry))
                self._apply_entry(entry)
            self.tentative_log.clear()
        else:
            for entry in self.tentative_log:
                self._apply_entry(entry)

    def submit_booking(self, room, desired_slot, fallback_slot, user):
        """本地离线提交带备选时段合并过程的日程预约写入。"""
        self.logical_clock += 1
        op_id = (self.logical_clock, self.replica_id)
        entry = (op_id, "BOOK", room, desired_slot, fallback_slot, user)
        self.seen_ids.add(op_id)
        self.tentative_log.append(entry)
        self.rebuild_state()
        return op_id

    def anti_entropy_sync(self, peer):
        """成对反熵交换已提交与暂定写日志，推进主副本提交序并收敛两侧视图。"""
        committed_ids = {e[0] for _, e in self.committed_log} | {
            e[0] for _, e in peer.committed_log
        }
        merged_committed = {csn: e for csn, e in self.committed_log}
        for csn, e in peer.committed_log:
            merged_committed[csn] = e
        pool = {e[0]: e for e in self.tentative_log + peer.tentative_log}
        for cid in committed_ids:
            pool.pop(cid, None)

        for node in (self, peer):
            node.committed_log = sorted(merged_committed.items(), key=lambda x: x[0])
            node.tentative_log = list(pool.values())
            node.seen_ids = committed_ids | set(pool.keys())
            max_ts = max([op[0] for op in node.seen_ids], default=0)
            node.logical_clock = max(node.logical_clock, max_ts)
            node.rebuild_state()
        if self.is_primary or peer.is_primary:
            primary = self if self.is_primary else peer
            other = peer if self.is_primary else self
            other.committed_log = list(primary.committed_log)
            other.tentative_log = []
            other.rebuild_state()


# =====================================================================
# 2. Chord 结构化 DHT 指状表路由、稳定化协议与 Kademlia 异或选路
# =====================================================================
def in_strict_open(x, a, b):
    """判定标识符 x 是否严格位于环上顺时针开区间 (a, b) 内。"""
    if a < b:
        return a < x < b
    if a > b:
        return x > a or x < b
    return x != a


def in_half_open_right(x, a, b):
    """判定标识符 x 是否位于环上顺时针左开右闭区间 (a, b] 内。"""
    if a == b:
        return True
    return x == b or in_strict_open(x, a, b)


class ChordNode:
    """m 位标识符空间上的 Chord 节点，维护后继、前驱与长度为 m 的指状表。"""

    def __init__(self, node_id, m_bits):
        self.node_id = node_id
        self.m_bits = m_bits
        self.ring_size = 1 << m_bits
        self.successor = node_id
        self.predecessor = None
        self.finger = [node_id] * m_bits

    def closest_preceding_node(self, key, directory):
        """自最高跨度向下检索指状表，返回严格落在 (self, key) 内的最远存活跳点。"""
        for i in range(self.m_bits - 1, -1, -1):
            f_id = self.finger[i]
            if f_id in directory and in_strict_open(f_id, self.node_id, key):
                return directory[f_id]
        return directory[self.successor]

    def find_successor(self, key, directory):
        """沿指状表倍增缩距转发查询，定位键 key 的顺时针后继节点并统计路由转发跳数。"""
        curr = self
        hops = 0
        limit = len(directory) + 2
        while not in_half_open_right(key, curr.node_id, curr.successor):
            nxt = curr.closest_preceding_node(key, directory)
            if nxt.node_id == curr.node_id or hops > limit:
                break
            curr = nxt
            hops += 1
        return curr.successor, hops

    def join(self, bootstrap_node, directory):
        """新节点通过任意引导节点定位自身后继以接入 Chord 环。"""
        self.predecessor = None
        if bootstrap_node is None:
            self.successor = self.node_id
        else:
            succ_id, _ = bootstrap_node.find_successor(self.node_id, directory)
            self.successor = succ_id
        self.finger[0] = self.successor

    def stabilize(self, directory):
        """后台周期核验后继的前驱指针，发现新插入节点时修正后继并发出反向通知。"""
        succ = directory[self.successor]
        x = succ.predecessor
        if x is not None and x in directory and in_strict_open(
            x, self.node_id, self.successor
        ):
            self.successor = x
            succ = directory[self.successor]
        self.finger[0] = self.successor
        succ.notify(self.node_id)

    def notify(self, candidate_id):
        """接收上游节点通告，当候选者比既有前驱更贴近自身时更新前驱指针。"""
        if self.predecessor is None or in_strict_open(
            candidate_id, self.predecessor, self.node_id
        ):
            self.predecessor = candidate_id

    def fix_fingers(self, directory):
        """刷新全部 m 项指状表槽位 finger[i] = successor((n + 2^i) mod 2^m)。"""
        for i in range(self.m_bits):
            start = (self.node_id + (1 << i)) % self.ring_size
            succ_id, _ = self.find_successor(start, directory)
            self.finger[i] = succ_id


def kademlia_xor_lookup(nodes, start_id, target_key, m_bits=8):
    """在按最高不同比特位前缀组织的 Kademlia 路由表中按异或距离迭代逼近目标。"""
    sorted_peers = sorted(nodes)
    buckets_of = {}
    for u in sorted_peers:
        bmap = {}
        for v in sorted_peers:
            if u == v:
                continue
            dist = u ^ v
            prefix_bit = dist.bit_length() - 1
            # 模拟 k=2 桶按在线时长保留稳定节点并用于并行选路
            bmap.setdefault(prefix_bit, []).append(v)
        buckets_of[u] = bmap

    curr = start_id
    best_dist = curr ^ target_key
    path = [curr]
    while best_dist > 0:
        bmap = buckets_of[curr]
        candidates = [v for peers in bmap.values() for v in peers[:2]]
        if not candidates:
            break
        nxt = min(candidates, key=lambda v: v ^ target_key)
        if (nxt ^ target_key) >= best_dist:
            break
        curr = nxt
        best_dist = curr ^ target_key
        path.append(curr)
    return path, best_dist


# =====================================================================
# 3. Merkle 树增量对账与 BitTorrent 稀缺优先及一报还一报激励
# =====================================================================
def _sha256_hex(text):
    return hashlib.sha256(text.encode("utf-8")).hexdigest()[:16]


def build_merkle_levels(kv_list):
    """为长度为 2 的幂的有序键值槽位列表构造自叶至根的 Merkle 哈希树层级。"""
    leaves = [_sha256_hex(f"{k}={v}") for k, v in kv_list]
    levels = [leaves]
    cur = leaves
    while len(cur) > 1:
        cur = [
            _sha256_hex(cur[i] + "|" + cur[i + 1]) for i in range(0, len(cur), 2)
        ]
        levels.append(cur)
    return levels


def merkle_reconcile_diff(levels_a, levels_b):
    """自树根向下仅展开哈希失配的子树分支，返回差异叶索引集合与累计哈希比对次数。"""
    comparisons = 0
    diffs = []

    def descend(lvl, idx):
        nonlocal comparisons
        comparisons += 1
        if levels_a[lvl][idx] == levels_b[lvl][idx]:
            return
        if lvl == 0:
            diffs.append(idx)
            return
        descend(lvl - 1, idx * 2)
        descend(lvl - 1, idx * 2 + 1)

    descend(len(levels_a) - 1, 0)
    return diffs, comparisons


def select_rarest_piece(local_have, peer_bitfields):
    """在本地缺失且邻居持有的分片集合中挑选全群副本数最少的稀缺分片。"""
    counts = {}
    for bf in peer_bitfields:
        for p in bf:
            if p not in local_have:
                counts[p] = counts.get(p, 0) + 1
    if not counts:
        return None
    return min(counts.items(), key=lambda item: (item[1], item[0]))[0]


def tit_for_tat_unchoke(upload_rates_from_peers, regular_slots=4, optimistic_peer=None):
    """按对端向本机贡献的下载速率降序畅通前 k 名互惠节点，并附带 1 个乐观畅通槽位。"""
    ranked = sorted(
        [(peer, rate) for peer, rate in upload_rates_from_peers.items() if rate > 0],
        key=lambda x: (-x[1], x[0]),
    )
    unchoked = [peer for peer, _ in ranked[:regular_slots]]
    if optimistic_peer is not None and optimistic_peer not in unchoked:
        unchoked.append(optimistic_peer)
    return unchoked


# =====================================================================
# 4. 惰性释放一致性（LRC）分布式共享内存孪生页与差异合并
# =====================================================================
def count_sequential_false_sharing_transfers(num_pairs):
    """顺序一致性单写者整页失效协议下，两节点交替写同一页不同槽位触发的整页传输次数。"""
    # 每次节点交替获取排他写权限均触发一次 4 KiB 整页跨网迁移与对端失效
    return num_pairs * 2


class LRCNode:
    """支持多写者孪生页（Twin）与字节差异（Diff）惰性合并的软件 DSM 节点。"""

    def __init__(self, node_id, num_nodes, page_words=16):
        self.node_id = node_id
        self.vc = [0] * num_nodes
        self.page = [0] * page_words
        self.twin = None
        self.valid = True
        self.diff_store = []
        self.pending_notices = []

    def write_word(self, offset, value):
        """首次写共享页时拷贝干净孪生页解除写保护，后续同区间写入零网络开销原地执行。"""
        if not self.valid:
            self.fault_and_apply_diffs()
        if self.twin is None:
            self.twin = list(self.page)
        self.page[offset] = value

    def _flush_local_diff(self):
        """对比当前脏页与孪生页生成紧凑差异字典，销毁孪生页并推进本节点向量区间。"""
        if self.twin is None:
            return None
        diff = {
            i: cur for i, (old, cur) in enumerate(zip(self.twin, self.page)) if old != cur
        }
        self.twin = None
        if not diff:
            return None
        self.vc[self.node_id] += 1
        record = (self.node_id, tuple(self.vc), diff)
        self.diff_store.append(record)
        return record

    def read_word(self, offset):
        """读已失效页时触发缺页处理，按因果偏序拉取并重放缺失的差异记录。"""
        if not self.valid:
            self.fault_and_apply_diffs()
        return self.page[offset]

    def release(self):
        """释放锁时仅在本地封存当前写区间差异记录，推迟至下一次 acquire 再传播写通告。"""
        self._flush_local_diff()
        return list(self.diff_store), list(self.vc)

    def acquire_from(self, releaser_diffs, releaser_vc):
        """获取锁时仅接收前序释放者的增量写通告并将受影响页面标为失效。"""
        self._flush_local_diff()
        known = {(nid, vc_tag) for nid, vc_tag, _ in self.diff_store}
        new_notices = [rec for rec in releaser_diffs if (rec[0], rec[1]) not in known]
        if new_notices:
            self.pending_notices.extend(new_notices)
            self.valid = False
        self.vc = [max(a, b) for a, b in zip(self.vc, releaser_vc)]

    def fault_and_apply_diffs(self):
        """缺页陷入时按向量时钟和序关系按需应用增量差异，实现同页多写者无冲突合并。"""
        self.pending_notices.sort(key=lambda rec: (sum(rec[1]), rec[0]))
        for rec in self.pending_notices:
            _, _, diff = rec
            for idx, val in diff.items():
                self.page[idx] = val
            self.diff_store.append(rec)
        self.pending_notices.clear()
        self.valid = True


# =====================================================================
# 5. Plan 9 进程级私有命名空间与联合目录绑定
# =====================================================================
class Plan9Namespace:
    """模拟 Plan 9 进程私有命名空间挂载表及 REPLACE / BEFORE / AFTER 联合目录解析。"""

    def __init__(self, mounts=None):
        self.mounts = {k: list(v) for k, v in (mounts or {}).items()}

    def bind(self, mount_point, provider_dict, mode="REPLACE"):
        """将本地或远端 9P 服务导出的合成文件树绑定到当前进程命名空间挂载点。"""
        cur = self.mounts.get(mount_point, [])
        if mode == "REPLACE" or not cur:
            self.mounts[mount_point] = [provider_dict]
        elif mode == "BEFORE":
            self.mounts[mount_point] = [provider_dict] + cur
        elif mode == "AFTER":
            self.mounts[mount_point] = cur + [provider_dict]
        else:
            raise ValueError("不支持的绑定模式")

    def rfork_nameg(self):
        """模拟 rfork(RFNAMEG) 写时复制克隆父进程命名空间，后续绑定互不干扰。"""
        return Plan9Namespace(self.mounts)

    def open_read(self, full_path):
        """按最长前缀匹配挂载点，在联合目录链上依序检索并返回首个命中文件内容。"""
        best_mp = ""
        for mp in self.mounts:
            if full_path == mp or full_path.startswith(mp.rstrip("/") + "/"):
                if len(mp) > len(best_mp):
                    best_mp = mp
        if not best_mp:
            raise FileNotFoundError(full_path)
        rel = full_path[len(best_mp) :].lstrip("/")
        for tree in self.mounts[best_mp]:
            if rel in tree:
                return tree[rel]
        raise FileNotFoundError(full_path)
