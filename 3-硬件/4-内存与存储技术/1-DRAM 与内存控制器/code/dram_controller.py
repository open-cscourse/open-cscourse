"""3.4.1 DRAM 与内存控制器教学示意模型：地址映射、存储体时序状态机、控制器调度与分级刷新核算。"""


def map_dram_address(byte_addr, policy="cacheline_interleave", num_banks=16, row_bytes=8192, line_bytes=64):
    """将字节物理地址按指定映射策略拆解为 (row, bank, col) 三元组。"""
    line_idx = byte_addr // line_bytes
    cols_per_row = row_bytes // line_bytes
    if policy == "row_locality":
        col = line_idx % cols_per_row
        bank = (line_idx // cols_per_row) % num_banks
    elif policy == "cacheline_interleave":
        bank = line_idx % num_banks
        col = (line_idx // num_banks) % cols_per_row
    else:
        raise ValueError(f"unknown policy: {policy}")
    row = line_idx // (cols_per_row * num_banks)
    return row, bank, col


class DramBank:
    """周期精确的单个 DRAM 存储体状态机，核验 tRCD、tCL、tRP、tRAS 与列突发约束。"""

    def __init__(self, t_rcd=14, t_cl=14, t_rp=14, t_ras=32, t_burst=4):
        self.t_rcd, self.t_cl, self.t_rp = t_rcd, t_cl, t_rp
        self.t_ras, self.t_burst = t_ras, t_burst
        self.open_row = None
        self.act_cycle = 0
        self.pre_done_cycle = 0
        self.col_free_cycle = 0

    def precharge(self, now):
        """若当前有激活行，满足 tRAS 与列突发完成后发出 PRE 关闭行缓冲。"""
        if self.open_row is not None:
            t_pre = max(now, self.act_cycle + self.t_ras, self.col_free_cycle)
            self.pre_done_cycle = t_pre + self.t_rp
            self.open_row = None
        return self.pre_done_cycle

    def access(self, arrival_cycle, target_row):
        """服务单笔读请求，返回 (状态分类, 首笔数据就绪周期)。"""
        if self.open_row == target_row:
            t_rd = max(arrival_cycle, self.act_cycle + self.t_rcd, self.col_free_cycle)
            self.col_free_cycle = t_rd + self.t_burst
            return "HIT", t_rd + self.t_cl
        if self.open_row is None:
            t_act = max(arrival_cycle, self.pre_done_cycle)
            outcome = "CLOSED"
        else:
            t_act = self.precharge(arrival_cycle)
            outcome = "CONFLICT"
        self.open_row, self.act_cycle = target_row, t_act
        t_rd = t_act + self.t_rcd
        self.col_free_cycle = t_rd + self.t_burst
        return outcome, t_rd + self.t_cl


def pick_next_request(ready_q, open_row, hit_streak, policy="fr_fcfs", streak_cap=4):
    """在已到达就绪队列中按 FCFS、FR-FCFS 或带插队上限的公平策略选出下一笔请求下标。"""
    if policy == "fcfs" or open_row is None:
        return 0, 0
    if policy == "fair_cap" and hit_streak >= streak_cap and ready_q[0][2] != open_row:
        return 0, 0
    for idx, (_, _, req_row) in enumerate(ready_q):
        if req_row == open_row:
            new_streak = hit_streak + (1 if idx > 0 else 0)
            return idx, new_streak
    return 0, 0


def simulate_scheduler(requests, policy="fr_fcfs", streak_cap=4):
    """在共享存储体上模拟多线程请求调度，返回各线程平均访存延迟字典与总完成周期。"""
    pending = sorted(requests, key=lambda r: r[0])
    ready_q, bank, now, hit_streak = [], DramBank(), 0, 0
    latencies = {}
    while pending or ready_q:
        if not ready_q and pending and now < pending[0][0]:
            now = pending[0][0]
        while pending and pending[0][0] <= now:
            ready_q.append(pending.pop(0))
        idx, hit_streak = pick_next_request(ready_q, bank.open_row, hit_streak, policy, streak_cap)
        arr, tid, row = ready_q.pop(idx)
        _, done_cycle = bank.access(now, row)
        now = bank.col_free_cycle
        while pending and pending[0][0] <= now:
            ready_q.append(pending.pop(0))
        latencies.setdefault(tid, []).append(done_cycle - arr)
    avg_lat = {tid: round(sum(v) / len(v), 2) for tid, v in latencies.items()}
    return avg_lat, done_cycle


def calc_refresh_overhead(trefi_ns, trfc_ns, weak_row_ratio=0.01, slow_mult=4):
    """核算全行统一刷新与基于布隆过滤器的分级保持刷新（RAIDR）吞吐率损耗及节降比例。"""
    if trefi_ns <= 0 or trfc_ns < 0 or slow_mult < 1:
        raise ValueError("invalid refresh timing parameters")
    uniform_loss = trfc_ns / trefi_ns
    freq_scale = weak_row_ratio + (1.0 - weak_row_ratio) / slow_mult
    tiered_loss = uniform_loss * freq_scale
    saved_ratio = 1.0 - freq_scale
    return round(uniform_loss, 4), round(tiered_loss, 4), round(saved_ratio, 4)
