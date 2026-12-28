"""4.3.2 时间与一致性模型教学仿真实现（纯标准库）。

涵盖标量逻辑时钟、向量时钟与因果组播缓冲、混合逻辑时钟（HLC）、
线性一致性对比顺序一致性精确历史检验器、客户端四项会话保证以及
并半格无冲突复制数据类型（PN-Counter 与 OR-Set）。
"""


class LamportClock:
    """Leslie Lamport 标量逻辑时钟（保证 a -> b => L(a) < L(b)，反之不成立）。"""

    def __init__(self):
        self.time = 0

    def tick(self):
        self.time += 1
        return self.time

    def on_receive(self, msg_time):
        self.time = max(self.time, msg_time) + 1
        return self.time


def vc_leq(va, vb):
    """判定向量时钟偏序 va <= vb（逐分量小于或等于）。"""
    return all(x <= y for x, y in zip(va, vb))


def vc_happened_before(va, vb):
    """充要因果偏序判定 V(a) < V(b) <=> a -> b。"""
    return vc_leq(va, vb) and any(x < y for x, y in zip(va, vb))


def vc_concurrent(va, vb):
    """判定两个事件互无因果依赖而处于并发状态 V(a) || V(b)。"""
    return not vc_leq(va, vb) and not vc_leq(vb, va)


class CausalBroadcastNode:
    """基于向量时钟的因果组播节点（Birman-Schiper-Stephenson 交付缓冲协议）。"""

    def __init__(self, node_id, num_nodes):
        self.node_id = node_id
        self.num_nodes = num_nodes
        self.vc = [0] * num_nodes
        self.hold_back = []
        self.delivered = []

    def broadcast(self, payload):
        """递增本节点维计数并生成携带向量时钟快照的组播报文。"""
        self.vc[self.node_id] += 1
        msg = (self.node_id, tuple(self.vc), payload)
        self.delivered.append((self.node_id, payload, tuple(self.vc)))
        return msg

    def _can_deliver(self, sender, msg_vc):
        """核验发送者维恰为下一序号，且其余前置因果依赖维均已在本地交付。"""
        if msg_vc[sender] != self.vc[sender] + 1:
            return False
        return all(
            msg_vc[k] <= self.vc[k]
            for k in range(self.num_nodes)
            if k != sender
        )

    def receive(self, msg):
        """接收乱序网络报文，因果前置未齐备时暂存挂起队列，齐备后连锁解锁交付。"""
        self.hold_back.append(msg)
        progressed = True
        while progressed:
            progressed = False
            for item in list(self.hold_back):
                sender, msg_vc, payload = item
                if self._can_deliver(sender, msg_vc):
                    self.hold_back.remove(item)
                    self.vc[sender] = msg_vc[sender]
                    self.delivered.append((sender, payload, msg_vc))
                    progressed = True


class HybridLogicalClock:
    """混合逻辑时钟 HLC，紧贴物理墙上时钟 pt 同时保持严格因果单调递增。"""

    def __init__(self):
        self.l = 0
        self.c = 0

    def local_or_send(self, pt_ms):
        old_l = self.l
        self.l = max(old_l, pt_ms)
        self.c = (self.c + 1) if self.l == old_l else 0
        return (self.l, self.c)

    def receive(self, pt_ms, msg_l, msg_c):
        old_l = self.l
        self.l = max(old_l, msg_l, pt_ms)
        if self.l == old_l == msg_l:
            self.c = max(self.c, msg_c) + 1
        elif self.l == old_l:
            self.c += 1
        elif self.l == msg_l:
            self.c = msg_c + 1
        else:
            self.c = 0
        return (self.l, self.c)


def check_register_history(ops, require_realtime=True, init_val=0):
    """检验单寄存器读写历史是否满足线性一致性或顺序一致性。

    ops 元素为 (proc, kind, val, t_inv, t_res)，其中 kind 为 'W' 或 'R'。
    require_realtime=True 检验线性一致性（保留跨进程全局实时先后约束）；
    require_realtime=False 检验顺序一致性（仅保留同一进程内部程序顺序约束）。
    """
    n = len(ops)

    def must_precede(j, i):
        if require_realtime:
            return ops[j][4] < ops[i][3]
        return ops[j][0] == ops[i][0] and ops[j][4] < ops[i][3]

    memo = set()

    def search(mask, cur_val):
        if mask == (1 << n) - 1:
            return True
        state = (mask, cur_val)
        if state in memo:
            return False
        for i in range(n):
            if mask & (1 << i):
                continue
            # 若存在尚未安放的前置必先操作 j，则操作 i 当前不可作为下一生效点
            if any(not (mask & (1 << j)) and must_precede(j, i) for j in range(n)):
                continue
            _, kind, val, _, _ = ops[i]
            if kind == "R" and val == cur_val:
                if search(mask | (1 << i), cur_val):
                    return True
            elif kind == "W":
                if search(mask | (1 << i), val):
                    return True
        memo.add(state)
        return False

    return search(0, init_val)


class AsyncReplica:
    """支持版本向量追踪的异步复制存储副本，用于演示四项客户端会话保证。"""

    def __init__(self, replica_id, num_replicas):
        self.replica_id = replica_id
        self.vv = [0] * num_replicas
        self.store = {}
        self.op_log = []

    def apply_remote_entry(self, entry):
        origin, seq, dep_vv, key, val = entry
        if seq == self.vv[origin] + 1 and vc_leq(dep_vv, self.vv):
            self.store[key] = val
            self.vv[origin] = seq
            self.op_log.append(entry)
            return True
        return False


class SessionClient:
    """携带已读与已写版本向量令牌以兑现四项会话保证的客户端。"""

    def __init__(self, num_replicas):
        self.read_vv = [0] * num_replicas
        self.write_vv = [0] * num_replicas

    def write(self, replica, key, val, writes_follow_reads=True):
        """满足单调写（要求副本追平 write_vv）与写后读跟随（要求追平 read_vv）。"""
        dep = list(self.write_vv)
        if writes_follow_reads:
            dep = [max(w, r) for w, r in zip(dep, self.read_vv)]
        if not vc_leq(dep, replica.vv):
            return False
        rid = replica.replica_id
        next_seq = replica.vv[rid] + 1
        entry = (rid, next_seq, tuple(dep), key, val)
        replica.store[key] = val
        replica.vv[rid] = next_seq
        replica.op_log.append(entry)
        self.write_vv = [max(w, v) for w, v in zip(self.write_vv, replica.vv)]
        return True

    def read(self, replica, key, read_your_writes=True, monotonic_reads=True):
        """满足读己之所写（追平 write_vv）与单调读（追平 read_vv），拒绝时光倒流。"""
        req = [0] * len(replica.vv)
        if read_your_writes:
            req = [max(a, b) for a, b in zip(req, self.write_vv)]
        if monotonic_reads:
            req = [max(a, b) for a, b in zip(req, self.read_vv)]
        if not vc_leq(req, replica.vv):
            return (False, None)
        self.read_vv = [max(r, v) for r, v in zip(self.read_vv, replica.vv)]
        return (True, replica.store.get(key))


class LWWRegister:
    """按物理时间戳最后写入胜出寄存器（演示时钟偏斜下静默丢弃并发写入）。"""

    def __init__(self, value=None, phys_ts=-1):
        self.value = value
        self.phys_ts = phys_ts

    def write(self, value, phys_ts):
        if phys_ts >= self.phys_ts:
            self.value = value
            self.phys_ts = phys_ts

    def merge(self, other):
        if other.phys_ts > self.phys_ts or (
            other.phys_ts == self.phys_ts and str(other.value) > str(self.value)
        ):
            self.value = other.value
            self.phys_ts = other.phys_ts


class PNCounter:
    """基于状态的并半格正负计数器（PN-Counter CRDT）。"""

    def __init__(self, node_id, num_nodes):
        self.node_id = node_id
        self.p = [0] * num_nodes
        self.n = [0] * num_nodes

    def inc(self, delta=1):
        self.p[self.node_id] += delta

    def dec(self, delta=1):
        self.n[self.node_id] += delta

    def value(self):
        return sum(self.p) - sum(self.n)

    def clone(self):
        cp = PNCounter(self.node_id, len(self.p))
        cp.p, cp.n = list(self.p), list(self.n)
        return cp

    def merge(self, other):
        """逐维取最大值构成最小上界，天然满足交换律、结合律与幂等律。"""
        self.p = [max(a, b) for a, b in zip(self.p, other.p)]
        self.n = [max(a, b) for a, b in zip(self.n, other.n)]
        return self


class ORSet:
    """观察移除集合（Observed-Remove Set CRDT，并发增删下保持新增优先确定性收敛）。"""

    def __init__(self, node_id):
        self.node_id = node_id
        self.seq = 0
        self.adds = {}
        self.tombstones = set()

    def add(self, elem):
        """为每次新增绑定全局唯一标签 (node_id, seq)，区别于历史已删除实例。"""
        self.seq += 1
        tag = (self.node_id, self.seq)
        self.adds.setdefault(elem, set()).add(tag)
        return tag

    def remove(self, elem):
        """仅将当前本地已观察到的存活标签打入墓碑集，绝不误杀未知并发新标签。"""
        observed = self.adds.get(elem, set()) - self.tombstones
        self.tombstones.update(observed)

    def elements(self):
        return {
            elem
            for elem, tags in self.adds.items()
            if len(tags - self.tombstones) > 0
        }

    def clone(self):
        cp = ORSet(self.node_id)
        cp.seq = self.seq
        cp.adds = {k: set(v) for k, v in self.adds.items()}
        cp.tombstones = set(self.tombstones)
        return cp

    def merge(self, other):
        """对存活标签集与墓碑集分别取并集，构成严格并半格算子。"""
        for elem, tags in other.adds.items():
            self.adds.setdefault(elem, set()).update(tags)
        self.tombstones.update(other.tombstones)
        return self
