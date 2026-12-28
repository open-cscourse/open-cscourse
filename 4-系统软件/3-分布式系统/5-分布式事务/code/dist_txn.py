"""4.3.5 分布式事务教学示意代码。

涵盖强严格两阶段锁（SS2PL + Wound-Wait 防死锁）、MVCC 快照隔离写偏斜与 SSI 拦截、
带预写日志（WAL）的两阶段提交（2PC）与崩溃恢复、Google Spanner TrueTime 提交等待与外部一致性，
以及 Percolator 主锁去中心化两阶段提交与 Saga 逆向补偿长事务。
"""


class SS2PLLockManager:
    """强严格两阶段锁管理器，结合 Wound-Wait 时间戳规避跨事务死锁。"""

    def __init__(self):
        self.exclusive = {}  # key -> (holder_txid, holder_ts)
        self.aborted = set()

    def acquire_x(self, txid, tx_ts, key):
        """申请排他锁；老事务（时间戳更小）抢占年轻持锁者，年轻事务则等待。"""
        if key not in self.exclusive:
            self.exclusive[key] = (txid, tx_ts)
            return "GRANTED"
        holder_id, holder_ts = self.exclusive[key]
        if holder_id == txid:
            return "GRANTED"
        if tx_ts < holder_ts:
            # Wound-Wait 老事务击伤年轻事务并迫使其回滚放锁，等待边仅从年轻指向年老，必无环
            self.release_all(holder_id)
            self.aborted.add(holder_id)
            self.exclusive[key] = (txid, tx_ts)
            return "WOUNDED_HOLDER_AND_GRANTED"
        return "WAIT"

    def release_all(self, txid):
        """事务提交或回滚时一次性统一释放持有的全部锁（SS2PL 铁律）。"""
        for k in [k for k, (h, _) in self.exclusive.items() if h == txid]:
            del self.exclusive[k]


class MVCCStore:
    """多版本并发控制存储，对比快照隔离（SI）写偏斜异常与可串行化快照隔离（SSI）拦截。"""

    def __init__(self, init_kv):
        self.clock = 10
        self.versions = {k: [(10, v)] for k, v in init_kv.items()}

    def begin(self):
        return {"start_ts": self.clock, "read_set": set(), "write_set": {}}

    def read(self, txn, key):
        """无锁读取提交时间戳不超过 start_ts 的最新已提交版本。"""
        txn["read_set"].add(key)
        chain = self.versions.get(key, [])
        for ts, val in reversed(chain):
            if ts <= txn["start_ts"]:
                return val
        return None

    def write(self, txn, key, val):
        txn["write_set"][key] = val

    def _has_newer_version(self, keys, start_ts):
        return any(
            self.versions.get(k, [(0, None)])[-1][0] > start_ts for k in keys
        )

    def commit(self, txn, serializable=False):
        """serializable=False 为标准快照隔离；serializable=True 额外核验读集拦截写偏斜。"""
        # 先提交者胜出（First-Committer-Wins）拦截并发写写覆盖冲突
        if self._has_newer_version(txn["write_set"], txn["start_ts"]):
            return False, None
        # 可串行化护栏检测读集在快照后是否被并发改写（阻断读写反依赖环）
        if serializable and self._has_newer_version(txn["read_set"], txn["start_ts"]):
            return False, None
        self.clock += 5
        cts = self.clock
        for k, v in txn["write_set"].items():
            self.versions.setdefault(k, []).append((cts, v))
        return True, cts


class TwoPhaseParticipant:
    """带预写日志（WAL）与不确定等待态锁保护的两阶段提交分片参与者。"""

    def __init__(self, name, balances):
        self.name = name
        self.balances = dict(balances)
        self.locks = {}       # account -> txid
        self.in_doubt = {}    # txid -> {account: new_balance}
        self.wal = []         # 持久化预写日志列表

    def prepare(self, txid, deltas):
        """阶段一校验锁与余额约束；投赞成票前必须先将 PREPARED 记录刷入 WAL。"""
        if any(a in self.locks and self.locks[a] != txid for a in deltas):
            self.wal.append(("ABORT", txid))
            return False
        patch = {a: self.balances.get(a, 0) + d for a, d in deltas.items()}
        if any(bal < 0 for bal in patch.values()):
            self.wal.append(("ABORT", txid))
            return False
        for acc in patch:
            self.locks[acc] = txid
        self.wal.append(("PREPARED", txid, patch))
        self.in_doubt[txid] = patch
        return True

    def decide(self, txid, commit):
        """阶段二按协调者裁决提交或回滚，幂等刷盘并统一释放 SS2PL 锁。"""
        tag = "COMMIT" if commit else "ABORT"
        if (tag, txid) not in self.wal:
            self.wal.append((tag, txid))
        if commit and txid in self.in_doubt:
            self.balances.update(self.in_doubt[txid])
        self.in_doubt.pop(txid, None)
        for acc in [a for a, holder in self.locks.items() if holder == txid]:
            del self.locks[acc]


class TwoPhaseCoordinator:
    """两阶段提交协调者，全票赞成方可在 WAL 记 COMMIT，任一否决或失联即全局 ABORT。"""

    def __init__(self):
        self.wal = []

    def execute(self, txid, plan, crash_after_prepare=False):
        """plan 为 [(participant, deltas), ...]；全票 Yes 时先写协调者 COMMIT 日志再下发。"""
        votes = []
        for part, deltas in plan:
            votes.append(part.prepare(txid, deltas))
        if crash_after_prepare:
            return "COORDINATOR_CRASHED_IN_DOUBT"
        decision = all(votes)
        self.wal.append(("COMMIT" if decision else "ABORT", txid))
        for part, _ in plan:
            part.decide(txid, commit=decision)
        return "COMMITTED" if decision else "ABORTED"

    def recover(self, txid, participants):
        """崩溃重启后扫描协调者 WAL；未见 COMMIT 记录则按假定回滚原则统一清理。"""
        committed = ("COMMIT", txid) in self.wal
        if not committed and ("ABORT", txid) not in self.wal:
            self.wal.append(("ABORT", txid))
        for part in participants:
            part.decide(txid, commit=committed)
        return "RECOVERED_COMMIT" if committed else "RECOVERED_ABORT"


class TrueTimeClock:
    """模拟 Google Spanner TrueTime 有界误差物理时钟接口。"""

    def __init__(self, abs_time_ms, skew_ms, eps_ms):
        assert abs(skew_ms) <= eps_ms
        self.abs_time = abs_time_ms
        self.skew = skew_ms
        self.eps = eps_ms

    def now(self):
        """返回保证覆盖真实时刻 abs_time 的误差区间 [earliest, latest]。"""
        local = self.abs_time + self.skew
        return (local - self.eps, local + self.eps)

    def after(self, ts):
        """仅当当前可能的最早真实时刻已严格大于 ts 时才返回 True。"""
        return self.now()[0] > ts

    def advance(self, dt_ms):
        self.abs_time += dt_ms


def spanner_commit_with_wait(clock, max_prepare_ts=0):
    """按 Spanner Start 与 Commit-Wait 两条规则分配外部一致性提交时间戳。"""
    # Start 规则要求全局提交戳 s 不小于协调者当前 TT.now().latest 与各分片预备戳
    _, latest = clock.now()
    s = max(latest, max_prepare_ts + 1)
    waited_ms = 0
    # Commit-Wait 规则强制推迟锁释放与对外可见，直至 TT.now().earliest > s
    while not clock.after(s):
        clock.advance(1)
        waited_ms += 1
    return s, clock.abs_time, waited_ms


def can_serve_lockfree_readonly(s_read, paxos_safe_ts, indoubt_prepare_timestamps):
    """核验本地副本安全时间水位 t_safe 是否已追平无锁只读快照戳 s_read。"""
    tm_safe_ts = min(indoubt_prepare_timestamps) - 1 if indoubt_prepare_timestamps else float("inf")
    t_safe = min(paxos_safe_ts, tm_safe_ts)
    return t_safe >= s_read


class PercolatorStore:
    """模拟 Google Percolator 主锁（Primary Lock）原子翻转与崩溃自愈提交。"""

    def __init__(self):
        self.data = {}    # (key, start_ts) -> val
        self.locks = {}   # key -> (start_ts, primary_key)
        self.writes = {}  # key -> [(commit_ts, start_ts), ...]

    def prewrite(self, start_ts, mutations, primary):
        """阶段一锁定所有待写键，所有从锁均记录指向 primary 主锁的定位指针。"""
        for k in mutations:
            if k in self.locks:
                return False
            latest_w = self.writes.get(k, [(0, 0)])[-1][0]
            if latest_w >= start_ts:
                return False
        for k, v in mutations.items():
            self.data[(k, start_ts)] = v
            self.locks[k] = (start_ts, primary)
        return True

    def commit_primary(self, start_ts, commit_ts, primary):
        """阶段二单行原子摘除主锁并写入 Write 记录，构成整笔事务唯一生效点。"""
        if self.locks.get(primary) != (start_ts, primary):
            return False
        del self.locks[primary]
        self.writes.setdefault(primary, []).append((commit_ts, start_ts))
        return True

    def _resolve_stale_lock(self, key):
        """读者遇到崩溃残留从锁时，回查主锁行状态以确定性推进提交或清理回滚。"""
        lock_ts, primary = self.locks[key]
        pri_commits = [cts for cts, sts in self.writes.get(primary, []) if sts == lock_ts]
        if pri_commits:
            # 主锁已原子提交，代为将从锁前滚（Roll-Forward）转为可见 Write 记录
            del self.locks[key]
            self.writes.setdefault(key, []).append((pri_commits[0], lock_ts))
        else:
            # 主锁未提交，代为摘除主锁与当前残留从锁以完成回滚清理
            self.locks.pop(primary, None)
            self.locks.pop(key, None)

    def read(self, key, read_ts):
        if key in self.locks and self.locks[key][0] <= read_ts:
            self._resolve_stale_lock(key)
        for cts, sts in reversed(self.writes.get(key, [])):
            if cts <= read_ts:
                return self.data[(key, sts)]
        return None


def run_saga(steps):
    """执行跨异构服务 Saga 子事务链；任一步失败时按逆序触发幂等补偿动作。"""
    completed = []
    for idx, (forward_fn, compensate_fn) in enumerate(steps):
        if not forward_fn():
            for comp in reversed(completed):
                comp()
            return False, idx
        completed.append(compensate_fn)
    return True, len(steps)
