"""4.3.3 复制与共识教学仿真实现（确定性状态机、主备脑裂、CRAQ 链式复制、Paxos 与视图戳复制）。"""


class DeterministicKVStore:
    """确定性复制状态机示例，时间戳由主节点写入日志参数而非各副本读取本地墙上时钟。"""

    def __init__(self):
        self.data = {}

    def apply_entry(self, op, key, val, det_ts):
        """按已提交日志顺序确定性推进状态，杜绝本地时钟与随机源导致副本状态分叉。"""
        if op == "put":
            self.data[key] = (val, det_ts)
        elif op == "append":
            prev_val, _ = self.data.get(key, ("", 0))
            self.data[key] = (prev_val + val, det_ts)
        else:
            raise ValueError(f"unsupported op {op}")
        return self.data[key]


def simulate_split_brain_vs_quorum(total_nodes, side_a_nodes, side_b_nodes):
    """对比网络分区下无仲裁主备切换的双主脑裂与多数派法定人数（Quorum）防脑裂保护。"""
    majority = total_nodes // 2 + 1
    # 无共识仲裁时，两侧主节点各自独立接受写入，导致同一主键产生分叉值
    unquorumed_writes = {"side_a": "val_from_old_primary", "side_b": "val_from_new_primary"}
    # 多数派仲裁下，只有节点数 >= majority 的分区允许提交写入
    quorum_writes = {}
    if side_a_nodes >= majority:
        quorum_writes["side_a"] = "val_from_side_a"
    if side_b_nodes >= majority:
        quorum_writes["side_b"] = "val_from_side_b"
    return {
        "majority_needed": majority,
        "unquorumed_diverged": len(unquorumed_writes) > 1,
        "quorum_active_sides": len(quorum_writes),
        "quorum_commits": quorum_writes,
    }


class CRAQChain:
    """支持干净与脏版本区分的分摊查询链式复制（CRAQ），在全体副本上提供线性一致读。"""

    def __init__(self, num_nodes):
        if num_nodes < 2:
            raise ValueError("CRAQ chain requires at least 2 nodes")
        self.num_nodes = num_nodes
        self.nodes = [{} for _ in range(num_nodes)]  # node_idx -> {key: [(ver, val, clean)]}
        self.next_ver = {}
        self.tail_queries = 0

    def write_propagate_to_tail(self, key, val):
        """写请求从头节点沿链条流水传递至尾节点，前驱节点暂标为 Dirty，尾节点落盘即标为 Clean。"""
        ver = self.next_ver.get(key, 0) + 1
        self.next_ver[key] = ver
        for idx in range(self.num_nodes - 1):
            self.nodes[idx].setdefault(key, []).append((ver, val, False))
        # 尾节点收到即全局提交，直接记录为 Clean 并裁剪本键旧版本
        self.nodes[-1][key] = [(ver, val, True)]
        return ver

    def read_linearizable(self, node_idx, key):
        """任意节点服务强一致读，最新版本为 Clean 直接本地返回，为 Dirty 则向尾节点查询提交号。"""
        versions = self.nodes[node_idx].get(key, [])
        if not versions:
            return None, "empty"
        latest_ver, latest_val, is_clean = versions[-1]
        if is_clean:
            return (latest_ver, latest_val), "local_clean"
        # 命中并发在途脏版本，回查尾节点最新已提交版本号以严守线性一致性
        self.tail_queries += 1
        tail_committed_ver, tail_val, _ = self.nodes[-1][key][-1]
        for ver, val, _ in reversed(versions):
            if ver == tail_committed_ver:
                return (ver, val), "tail_version_query"
        return (tail_committed_ver, tail_val), "tail_version_query"

    def write_reverse_ack(self, key, committed_ver):
        """尾节点提交确认沿链反向回传，沿途节点将对应版本转为 Clean 并回收更旧历史版本。"""
        for idx in range(self.num_nodes - 2, -1, -1):
            versions = self.nodes[idx].get(key, [])
            updated = []
            for ver, val, clean in versions:
                if ver < committed_ver:
                    continue
                if ver == committed_ver:
                    updated.append((ver, val, True))
                else:
                    updated.append((ver, val, clean))
            self.nodes[idx][key] = updated


class PaxosAcceptor:
    """单决议 Paxos（Synod）接受者，持久化维护最高承诺号与最高已接受提案。"""

    def __init__(self, node_id):
        self.node_id = node_id
        self.promised_n = -1
        self.accepted_n = -1
        self.accepted_v = None

    def on_prepare(self, n):
        """第一阶段 Prepare，若提案号严格大于已承诺号则刷新承诺并回传已接受最高提案。"""
        if n > self.promised_n:
            self.promised_n = n
            return True, self.accepted_n, self.accepted_v
        return False, self.promised_n, None

    def on_accept(self, n, v):
        """第二阶段 Accept，仅当提案号不低于当前最高承诺号时持久化接受该提案。"""
        if n >= self.promised_n:
            self.promised_n = n
            self.accepted_n = n
            self.accepted_v = v
            return True
        return False


def paxos_prepare_phase(acceptors, target_ids, n):
    """执行 Paxos 第一阶段并根据 P2c 安全不变式选定第二阶段必须沿用的提案值。"""
    promises = []
    for idx in target_ids:
        ok, acc_n, acc_v = acceptors[idx].on_prepare(n)
        if ok:
            promises.append((acc_n, acc_v))
    if len(promises) <= len(acceptors) // 2:
        return False, None, False
    # 关键安全铁律，若多数派回包中存在已接受值，必须沿用 accepted_n 最大的那个值
    highest_acc_n, adopted_v = max(promises, key=lambda item: item[0])
    if highest_acc_n >= 0:
        return True, adopted_v, True
    return True, None, False


def paxos_run_round(acceptors, target_ids, n, candidate_v):
    """运行完整两阶段单决议 Paxos，返回是否被多数派批准、最终提案值及是否沿用历史值。"""
    ok_p1, prior_v, adopted = paxos_prepare_phase(acceptors, target_ids, n)
    if not ok_p1:
        return {"chosen": False, "phase": 1, "value": None, "adopted_prior": False}
    propose_v = prior_v if adopted else candidate_v
    acks = sum(1 for idx in target_ids if acceptors[idx].on_accept(n, propose_v))
    chosen = acks > len(acceptors) // 2
    return {"chosen": chosen, "phase": 2, "value": propose_v, "adopted_prior": adopted}


class VRReplica:
    """视图戳复制（Viewstamped Replication）副本状态。"""

    def __init__(self, node_id):
        self.node_id = node_id
        self.view = 0
        self.status = "NORMAL"
        self.log = []  # [(view, cmd)]，下标 + 1 即单调连续的 op_number
        self.commit_num = 0
        self.last_normal_view = 0


class VRCluster:
    """视图戳复制集群，演示正常态 1-RTT 单轮日志复制与主故障后的 View Change 恢复。"""

    def __init__(self, num_nodes):
        if num_nodes < 3 or num_nodes % 2 == 0:
            raise ValueError("VRCluster expects odd number of replicas >= 3")
        self.num_nodes = num_nodes
        self.majority = num_nodes // 2 + 1
        self.replicas = [VRReplica(i) for i in range(num_nodes)]

    def primary_id(self, view):
        return view % self.num_nodes

    def replicate_normal_op(self, view, cmd, reachable_ids):
        """正常模式下主节点免除第一阶段，单轮广播 PrepareOp 收齐多数派即推进 commit_num。"""
        p_id = self.primary_id(view)
        primary = self.replicas[p_id]
        if p_id not in reachable_ids or primary.view != view or primary.status != "NORMAL":
            return {"committed": False, "op_num": len(primary.log), "rtts": 0}

        primary.log.append((view, cmd))
        op_num = len(primary.log)
        acks = 1  # 主节点自身计 1 票
        for rid in reachable_ids:
            if rid == p_id:
                continue
            rep = self.replicas[rid]
            if rep.view == view and rep.status == "NORMAL" and len(rep.log) == op_num - 1:
                rep.log.append((view, cmd))
                rep.commit_num = max(rep.commit_num, primary.commit_num)
                acks += 1

        if acks >= self.majority:
            primary.commit_num = op_num
            for rid in reachable_ids:
                if rid != p_id and self.replicas[rid].view == view:
                    self.replicas[rid].commit_num = op_num
            return {"committed": True, "op_num": op_num, "rtts": 1}
        return {"committed": False, "op_num": op_num, "rtts": 1}

    def run_view_change(self, new_view, quorum_ids):
        """主节点故障后执行视图切换，从多数派日志中选取最新正常视图的最长日志接管服务。"""
        if len(quorum_ids) < self.majority:
            raise RuntimeError("view change requires at least a majority quorum")
        new_p = self.primary_id(new_view)
        if new_p not in quorum_ids:
            raise RuntimeError("new view primary must be reachable in quorum_ids")

        do_vc_msgs = []
        for rid in quorum_ids:
            rep = self.replicas[rid]
            if rep.view >= new_view:
                raise RuntimeError("new_view must strictly exceed current view")
            rep.status = "VIEW_CHANGE"
            rep.view = new_view
            do_vc_msgs.append((rep.last_normal_view, list(rep.log), rep.commit_num))

        # 依据最高最后正常视图号与最长日志长度选出权威日志，截断少数派孤立未提交脏尾
        _, best_log, _ = max(do_vc_msgs, key=lambda item: (item[0], len(item[1])))
        best_commit = max(item[2] for item in do_vc_msgs)

        for rid in quorum_ids:
            rep = self.replicas[rid]
            rep.log = list(best_log)
            rep.commit_num = best_commit
            rep.last_normal_view = new_view
            rep.status = "NORMAL"
        return {"new_primary": new_p, "log_len": len(best_log), "commit_num": best_commit}
