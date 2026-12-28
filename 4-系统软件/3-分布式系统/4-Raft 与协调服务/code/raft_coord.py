"""4.3.4 Raft 与协调服务教学仿真实现（纯标准库）。

覆盖核心机制
1. Raft 选举限制（Election Restriction）、前驱匹配与 Figure 8 本任期日志安全提交铁律；
2. 崩溃恢复持久化（currentTerm / votedFor / log）、快照截断（InstallSnapshot）与 ReadIndex 线性一致只读；
3. 在线成员变更多数派交集核验（直接切换脑裂 vs 单节点增删 / 联合共识）与内嵌去重表容错键值服务；
4. 协调服务租约临时键（TTL Lease）、版本监听（Watch）以及分布式锁单调防护令牌（Fencing Token）。
"""
import copy
import itertools


def is_candidate_log_up_to_date(cand_last_term, cand_last_idx, voter_last_term, voter_last_idx):
    """Raft 选举限制判定，候选人末尾日志按 (任期号, 索引号) 字典序不落后于投票者方可获票。"""
    if cand_last_term != voter_last_term:
        return cand_last_term > voter_last_term
    return cand_last_idx >= voter_last_idx


class DiskStore:
    """模拟节点非易失稳定存储，验证每次回复 RPC 前持久化三元组的崩溃恢复语义。"""

    def __init__(self):
        self.saved = {
            "current_term": 0,
            "voted_for": None,
            "log": [],
            "snapshot": {"last_idx": 0, "last_term": 0, "kv": {}, "dedup": {}},
        }
        self.fsync_count = 0

    def fsync_write(self, current_term, voted_for, log, snapshot=None):
        self.saved["current_term"] = current_term
        self.saved["voted_for"] = voted_for
        self.saved["log"] = copy.deepcopy(log)
        if snapshot is not None:
            self.saved["snapshot"] = copy.deepcopy(snapshot)
        self.fsync_count += 1

    def load(self):
        return copy.deepcopy(self.saved)


class RaftNode:
    """支持持久化恢复、前缀快照压缩、ReadIndex 强读与内嵌幂等去重状态机的教学 Raft 节点。"""

    def __init__(self, node_id, peers, disk=None):
        self.node_id = node_id
        self.peers = list(peers)  # 含自身在内的集群成员列表
        self.disk = disk if disk is not None else DiskStore()
        state = self.disk.load()
        self.current_term = state["current_term"]
        self.voted_for = state["voted_for"]
        self.log = state["log"]  # 元素为 {"idx": int, "term": int, "cmd": tuple}
        snap = state["snapshot"]
        self.last_included_index = snap["last_idx"]
        self.last_included_term = snap["last_term"]
        self.kv_store = snap["kv"]
        self.dedup_table = snap["dedup"]  # client_id -> (last_seq, last_result)

        # 易失状态在启动时由快照基线初始化，无需落盘
        self.role = "Follower"
        self.leader_id = None
        self.commit_index = self.last_included_index
        self.last_applied = self.last_included_index
        self.next_index = {}
        self.match_index = {}

    def persist(self, with_snapshot=False):
        snap = None
        if with_snapshot:
            snap = {
                "last_idx": self.last_included_index,
                "last_term": self.last_included_term,
                "kv": self.kv_store,
                "dedup": self.dedup_table,
            }
        self.disk.fsync_write(self.current_term, self.voted_for, self.log, snapshot=snap)

    def last_log_index(self):
        return self.log[-1]["idx"] if self.log else self.last_included_index

    def last_log_term(self):
        return self.log[-1]["term"] if self.log else self.last_included_term

    def term_at(self, idx):
        if idx == 0:
            return 0
        if idx == self.last_included_index:
            return self.last_included_term
        offset = idx - self.last_included_index - 1
        if 0 <= offset < len(self.log):
            return self.log[offset]["term"]
        return -1

    def entry_at(self, idx):
        offset = idx - self.last_included_index - 1
        return self.log[offset]

    def step_down(self, new_term, leader_id=None):
        self.current_term = new_term
        self.voted_for = None
        self.role = "Follower"
        self.leader_id = leader_id
        self.persist()

    def handle_request_vote(self, term, candidate_id, last_log_idx, last_log_term):
        if term < self.current_term:
            return self.current_term, False
        if term > self.current_term:
            self.step_down(term)
        can_vote = self.voted_for in (None, candidate_id)
        up_to_date = is_candidate_log_up_to_date(
            last_log_term, last_log_idx, self.last_log_term(), self.last_log_index()
        )
        if can_vote and up_to_date:
            self.voted_for = candidate_id
            self.persist()
            return self.current_term, True
        return self.current_term, False

    def handle_append_entries(self, term, leader_id, prev_idx, prev_term, entries, leader_commit):
        if term < self.current_term:
            return self.current_term, False
        if term > self.current_term:
            self.current_term = term
            self.voted_for = None
            self.persist()
        self.role = "Follower"
        self.leader_id = leader_id
        if prev_idx < self.last_included_index:
            return self.current_term, False
        if prev_idx > self.last_log_index() or self.term_at(prev_idx) != prev_term:
            self.persist()
            return self.current_term, False

        # 按日志匹配不变式对齐追加，仅在发现同索引不同任期冲突时截断未提交后缀
        changed = False
        for ent in entries:
            idx = ent["idx"]
            if idx <= self.last_included_index:
                continue
            if idx <= self.last_log_index():
                if self.term_at(idx) != ent["term"]:
                    cut = idx - self.last_included_index - 1
                    self.log = self.log[:cut]
                    self.log.append(copy.deepcopy(ent))
                    changed = True
            else:
                self.log.append(copy.deepcopy(ent))
                changed = True
        if changed:
            self.persist()
        if leader_commit > self.commit_index:
            self.commit_index = min(leader_commit, self.last_log_index())
            self.apply_committed()
        return self.current_term, True

    def apply_committed(self):
        """按严格相同日志顺序驱动确定性键值状态机，并将幂等去重表内嵌于状态机同事务演进。"""
        while self.last_applied < self.commit_index:
            self.last_applied += 1
            cmd = self.entry_at(self.last_applied)["cmd"]
            op = cmd[0]
            if op == "noop":
                continue
            _, client_id, seq, key, val = cmd
            prev = self.dedup_table.get(client_id)
            if prev is not None and seq <= prev[0]:
                continue
            if op == "put":
                self.kv_store[key] = val
            elif op == "append":
                self.kv_store[key] = self.kv_store.get(key, "") + val
            res = self.kv_store.get(key, "")
            self.dedup_table[client_id] = (seq, res)

    def advance_leader_commit(self, allow_unsafe_old_term=False):
        """推进主节点 commitIndex；标准 Raft 严禁仅凭副本数直接提交旧任期日志条目。"""
        quorum = len(self.peers) // 2 + 1
        for idx in range(self.last_log_index(), self.commit_index, -1):
            replicated = 1 + sum(
                1 for p in self.peers if p != self.node_id and self.match_index.get(p, 0) >= idx
            )
            term_ok = allow_unsafe_old_term or (self.term_at(idx) == self.current_term)
            if replicated >= quorum and term_ok:
                self.commit_index = idx
                self.apply_committed()
                break

    def take_snapshot(self):
        """在当前 lastApplied 处生成检查点快照，截断已应用前缀日志以释放空间并加速重启。"""
        if self.last_applied <= self.last_included_index:
            return
        snap_idx = self.last_applied
        snap_term = self.term_at(snap_idx)
        keep_offset = snap_idx - self.last_included_index
        self.log = self.log[keep_offset:]
        self.last_included_index = snap_idx
        self.last_included_term = snap_term
        self.persist(with_snapshot=True)

    def handle_install_snapshot(self, term, leader_id, last_idx, last_term, kv_snap, dedup_snap):
        if term < self.current_term:
            return self.current_term, False
        if term > self.current_term:
            self.step_down(term, leader_id=leader_id)
        if last_idx <= self.last_included_index:
            return self.current_term, True
        # 若本地日志在 last_idx 处任期吻合则保留后续后缀，否则清空旧日志
        if last_idx <= self.last_log_index() and self.term_at(last_idx) == last_term:
            keep_offset = last_idx - self.last_included_index
            self.log = self.log[keep_offset:]
        else:
            self.log = []
        self.last_included_index = last_idx
        self.last_included_term = last_term
        self.kv_store = copy.deepcopy(kv_snap)
        self.dedup_table = copy.deepcopy(dedup_snap)
        self.commit_index = max(self.commit_index, last_idx)
        self.last_applied = max(self.last_applied, last_idx)
        self.persist(with_snapshot=True)
        return self.current_term, True

    def read_local_unsafe(self, key):
        """反例，主节点不经多数派确认直读本地内存，在非对称网络分区下会返回陈旧脏数据。"""
        if self.role != "Leader":
            return False, "NOT_LEADER"
        return True, self.kv_store.get(key)


class RaftCluster:
    """确定性可控网络分区的教学 Raft 集群调度器。"""

    def __init__(self, node_ids):
        self.node_ids = list(node_ids)
        self.disks = {nid: DiskStore() for nid in self.node_ids}
        self.nodes = {nid: RaftNode(nid, self.node_ids, self.disks[nid]) for nid in self.node_ids}
        self.down = set()
        self.blocked_links = set()  # 存放被阻断的无向边 frozenset({a, b})

    def can_reach(self, src, dst):
        if src in self.down or dst in self.down:
            return False
        return frozenset((src, dst)) not in self.blocked_links

    def set_partition(self, group_a, group_b):
        for a in group_a:
            for b in group_b:
                self.blocked_links.add(frozenset((a, b)))

    def heal_network(self):
        self.blocked_links.clear()

    def crash_node(self, nid):
        self.down.add(nid)

    def restart_node(self, nid):
        self.down.discard(nid)
        self.nodes[nid] = RaftNode(nid, self.node_ids, self.disks[nid])

    def run_election(self, candidate_id):
        cand = self.nodes[candidate_id]
        if candidate_id in self.down:
            return False
        cand.current_term += 1
        cand.role = "Candidate"
        cand.voted_for = candidate_id
        cand.persist()
        votes = 1
        for peer_id in self.node_ids:
            if peer_id == candidate_id or not self.can_reach(candidate_id, peer_id):
                continue
            r_term, granted = self.nodes[peer_id].handle_request_vote(
                cand.current_term, candidate_id, cand.last_log_index(), cand.last_log_term()
            )
            if r_term > cand.current_term:
                cand.step_down(r_term)
                return False
            if granted:
                votes += 1
        if votes >= len(self.node_ids) // 2 + 1:
            cand.role = "Leader"
            cand.leader_id = candidate_id
            for p in self.node_ids:
                cand.next_index[p] = cand.last_log_index() + 1
                cand.match_index[p] = 0
            return True
        return False

    def append_on_leader(self, leader_id, cmd):
        ldr = self.nodes[leader_id]
        assert ldr.role == "Leader"
        ent = {"idx": ldr.last_log_index() + 1, "term": ldr.current_term, "cmd": cmd}
        ldr.log.append(ent)
        ldr.persist()
        return ent["idx"]

    def replicate_to_peer(self, leader_id, peer_id):
        ldr = self.nodes[leader_id]
        peer = self.nodes[peer_id]
        if ldr.role != "Leader" or not self.can_reach(leader_id, peer_id):
            return False
        nxt = ldr.next_index[peer_id]
        if nxt <= ldr.last_included_index:
            r_term, ok = peer.handle_install_snapshot(
                ldr.current_term,
                leader_id,
                ldr.last_included_index,
                ldr.last_included_term,
                ldr.kv_store,
                ldr.dedup_table,
            )
            if r_term > ldr.current_term:
                ldr.step_down(r_term)
                return False
            if ok:
                ldr.next_index[peer_id] = ldr.last_included_index + 1
                ldr.match_index[peer_id] = ldr.last_included_index
        while True:
            nxt = ldr.next_index[peer_id]
            prev_idx = nxt - 1
            prev_term = ldr.term_at(prev_idx)
            offset = nxt - ldr.last_included_index - 1
            entries = ldr.log[offset:] if offset >= 0 else []
            r_term, ok = peer.handle_append_entries(
                ldr.current_term, leader_id, prev_idx, prev_term, entries, ldr.commit_index
            )
            if r_term > ldr.current_term:
                ldr.step_down(r_term)
                return False
            if ok:
                ldr.match_index[peer_id] = ldr.last_log_index()
                ldr.next_index[peer_id] = ldr.last_log_index() + 1
                return True
            ldr.next_index[peer_id] = max(1, nxt - 1)
            if ldr.next_index[peer_id] <= ldr.last_included_index:
                return self.replicate_to_peer(leader_id, peer_id)

    def replicate_round(self, leader_id, targets=None, allow_unsafe_old_term=False):
        ldr = self.nodes[leader_id]
        peers = targets if targets is not None else [p for p in self.node_ids if p != leader_id]
        for p in peers:
            self.replicate_to_peer(leader_id, p)
        if ldr.role == "Leader":
            ldr.advance_leader_commit(allow_unsafe_old_term=allow_unsafe_old_term)
            # 再发一轮心跳把推进后的 leaderCommit 通知可达跟随者应用至状态机
            for p in peers:
                self.replicate_to_peer(leader_id, p)

    def read_index_linearizable(self, leader_id, key):
        """ReadIndex 线性一致只读，零日志落盘开销，靠一轮轻量空心跳确认主节点此刻仍在位。"""
        ldr = self.nodes[leader_id]
        if ldr.role != "Leader" or ldr.term_at(ldr.commit_index) != ldr.current_term:
            return False, "LEADER_NOT_READY"
        read_idx = ldr.commit_index
        acks = 1
        for p in self.node_ids:
            if p == leader_id or not self.can_reach(leader_id, p):
                continue
            prev_idx = ldr.last_log_index()
            r_term, _ = self.nodes[p].handle_append_entries(
                ldr.current_term, leader_id, prev_idx, ldr.term_at(prev_idx), [], ldr.commit_index
            )
            if r_term > ldr.current_term:
                ldr.step_down(r_term)
                return False, "STEPPED_DOWN"
            acks += 1
        if acks < len(self.node_ids) // 2 + 1:
            return False, "QUORUM_UNCONFIRMED"
        ldr.apply_committed()
        if ldr.last_applied < read_idx:
            return False, "APPLY_LAGGING"
        return True, ldr.kv_store.get(key)

    def client_write(self, leader_id, client_id, seq, op, key, val):
        ldr = self.nodes[leader_id]
        if ldr.role != "Leader":
            return False, "NOT_LEADER"
        cached = ldr.dedup_table.get(client_id)
        if cached is not None and seq <= cached[0]:
            return True, cached[1]
        idx = self.append_on_leader(leader_id, (op, client_id, seq, key, val))
        self.replicate_round(leader_id)
        if ldr.role == "Leader" and ldr.commit_index >= idx:
            return True, ldr.dedup_table[client_id][1]
        return False, "COMMIT_TIMEOUT"


def reproduce_figure8_scenario(commit_current_term_entry):
    """确定性复现 Raft 论文 Figure 8 旧任期条目幽灵覆盖反例与本任期条目间接安全提交。"""
    c = RaftCluster(["S1", "S2", "S3", "S4", "S5"])
    # 任期 1 全员同步首条基线日志 idx=1 (T1)
    assert c.run_election("S1")
    c.append_on_leader("S1", ("put", "init", 1, "x", "100"))
    c.replicate_round("S1")

    # (a) 任期 2 主节点 S1 追加 idx=2 (T2, x=200)，仅复制到 S2 后 S1 崩溃
    c.nodes["S1"].step_down(1)
    assert c.run_election("S1")  # T2
    c.append_on_leader("S1", ("put", "cA", 1, "x", "200"))
    c.replicate_to_peer("S1", "S2")
    c.crash_node("S1")

    # (b) 任期 3 S5 仅凭 {S3, S4, S5} 选票合法当选，本地追加 idx=2 (T3, x=999) 后被隔离
    c.set_partition(["S2"], ["S3", "S4", "S5"])
    assert c.run_election("S5")  # T3
    c.append_on_leader("S5", ("put", "cB", 1, "x", "999"))
    c.crash_node("S5")
    c.heal_network()

    # (c) 任期 4 S1 重启（本地磁盘仍处 T2，首轮 T3 因 S3,S4 已投 S5 未过半，次轮升至 T4 获 S1..S4 票当选）
    c.restart_node("S1")
    if not c.run_election("S1"):
        assert c.run_election("S1")  # T4
    c.replicate_round("S1", targets=["S2", "S3"], allow_unsafe_old_term=not commit_current_term_entry)
    premature_commit_idx = c.nodes["S1"].commit_index

    if commit_current_term_entry:
        # (e) 标准 Raft 在任期 4 追加本任期条目 idx=3 (T4) 并复制到 {S1, S2, S3}，连带安全提交 idx=2
        c.append_on_leader("S1", ("put", "cC", 1, "y", "400"))
        c.replicate_round("S1", targets=["S2", "S3"], allow_unsafe_old_term=False)
        safe_commit_idx = c.nodes["S1"].commit_index
        c.crash_node("S1")
        c.restart_node("S5")
        s5_won_t5 = c.run_election("S5") or c.run_election("S5")
        return {"commit_at_t4": safe_commit_idx, "s5_won_t5": s5_won_t5, "s2_x": c.nodes["S2"].kv_store["x"]}

    # (d) 若违规直提旧任期条目后 S1 崩溃，S5 重启升至任期 5 凭 T3 > T2 获 {S2..S5} 选票覆写 idx=2
    c.crash_node("S1")
    c.restart_node("S5")
    s5_won_t5 = c.run_election("S5") or c.run_election("S5")  # T5
    c.append_on_leader("S5", ("noop",))
    c.replicate_round("S5", targets=["S2", "S3", "S4"])
    return {
        "unsafe_commit_at_t4": premature_commit_idx,
        "s5_won_t5": s5_won_t5,
        "s2_log_idx2_val": c.nodes["S2"].entry_at(2)["cmd"][-1],
        "s4_applied_x": c.nodes["S4"].kv_store["x"],
    }


def has_disjoint_quorums(c_old, c_new):
    """检验从旧配置 c_old 非原子直接切换至新配置 c_new 时，是否存在互不相交的新旧多数派。"""
    old_set, new_set = set(c_old), set(c_new)
    q_old_size = len(old_set) // 2 + 1
    q_new_size = len(new_set) // 2 + 1
    for q_old in itertools.combinations(old_set, q_old_size):
        s_old = set(q_old)
        for q_new in itertools.combinations(new_set, q_new_size):
            if s_old.isdisjoint(q_new):
                return True
    return False


def is_joint_consensus_quorum(voters, c_old, c_new):
    """联合共识过渡配置 C_{old,new} 仲裁条件，投票集合须同时构成新旧两套配置的多数派。"""
    vset, old_set, new_set = set(voters), set(c_old), set(c_new)
    return len(vset & old_set) >= len(old_set) // 2 + 1 and len(vset & new_set) >= len(new_set) // 2 + 1


class CoordinationService:
    """模拟 etcd / ZooKeeper 风格的分布式协调服务核心原语（单调 Revision、TTL 租约、Watch 与防护锁）。"""

    def __init__(self):
        self.revision = 0
        self.kv = {}  # key -> {"val": str, "mod_rev": int, "lease": int|None}
        self.leases = {}  # lease_id -> {"ttl": int, "keys": set()}
        self.events = []  # 历史变更流 (rev, type, key, val)

    def grant_lease(self, lease_id, ttl):
        self.leases[lease_id] = {"ttl": ttl, "keys": set()}
        return lease_id

    def put(self, key, val, lease_id=None):
        self.revision += 1
        self.kv[key] = {"val": val, "mod_rev": self.revision, "lease": lease_id}
        if lease_id is not None:
            self.leases[lease_id]["keys"].add(key)
        self.events.append((self.revision, "PUT", key, val))
        return self.revision

    def expire_lease(self, lease_id):
        """由协调服务主节点写入租约撤销日志后确定性清理全部绑定临时键并触发监听事件。"""
        info = self.leases.pop(lease_id, None)
        if not info:
            return []
        expired_keys = sorted(info["keys"])
        for k in expired_keys:
            if k in self.kv and self.kv[k]["lease"] == lease_id:
                del self.kv[k]
                self.revision += 1
                self.events.append((self.revision, "DELETE", k, None))
        return expired_keys

    def watch_since(self, prefix, start_rev):
        return [ev for ev in self.events if ev[0] >= start_rev and ev[2].startswith(prefix)]

    def acquire_lock(self, lock_key, owner, lease_id):
        """基于键不存在原子创建获取互斥锁，返回单调递增的 ModRevision 作为防护令牌（Fencing Token）。"""
        if lock_key in self.kv:
            return False, None
        fencing_token = self.put(lock_key, owner, lease_id=lease_id)
        return True, fencing_token


class FencedStorageServer:
    """校验单调防护令牌（Fencing Token）的下游存储服务，拦截长 GC 停顿苏醒后的过期僵尸写入。"""

    def __init__(self):
        self.data = {}
        self.max_token_seen = {}

    def write_unfenced(self, resource, value):
        self.data[resource] = value
        return True

    def write_fenced(self, resource, value, fencing_token):
        highest = self.max_token_seen.get(resource, 0)
        if fencing_token < highest:
            return False
        self.max_token_seen[resource] = fencing_token
        self.data[resource] = value
        return True
