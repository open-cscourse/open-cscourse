"""3.5.3 总线与系统互连教学示意模型（含多主仲裁、分离事务、AXI 握手切片与乱序 ID、交叉开关与 QoS 及 PCIe 核算）。"""


def simulate_drr_arbiter(queues, quantums, steps):
    """按赤字轮询（DRR）策略调度多主设备请求队列，返回每次获胜的主设备编号与突发拍数序列。"""
    n = len(queues)
    pending = [list(q) for q in queues]
    deficits = [0] * n
    cursor = 0
    schedule = []
    for _ in range(steps):
        if not any(pending):
            break
        for _ in range(n):
            idx = cursor
            cursor = (cursor + 1) % n
            if not pending[idx]:
                deficits[idx] = 0
                continue
            deficits[idx] += quantums[idx]
            if pending[idx][0] <= deficits[idx]:
                beats = pending[idx].pop(0)
                deficits[idx] -= beats
                if not pending[idx]:
                    deficits[idx] = 0
                schedule.append((idx, beats))
                break
    return schedule


def compare_atomic_vs_split_bus(num_txns, addr_cycles=1, mem_latency=20, data_beats=4):
    """对比原子锁总线与地址数据解耦分离事务总线的总耗时周期、数据总线利用率及吞吐加速比。"""
    atomic_cycles = num_txns * (addr_cycles + mem_latency + data_beats)
    req_done, resp_free = 0, 0
    for _ in range(num_txns):
        req_done += addr_cycles
        resp_free = max(resp_free, req_done + mem_latency) + data_beats
    total_data = num_txns * data_beats
    return {
        "atomic_cycles": atomic_cycles, "split_cycles": resp_free,
        "atomic_util": round(total_data / atomic_cycles, 4),
        "split_util": round(total_data / resp_free, 4),
        "speedup": round(atomic_cycles / resp_free, 2),
    }


class AxiSkidBuffer:
    """切断前向 VALID 与反向 READY 组合路径的双槽寄存器切片（Skid Buffer）周期级状态机。"""

    def __init__(self):
        self.pipe_valid = False
        self.pipe_data = None
        self.skid_valid = False
        self.skid_data = None

    def outputs(self):
        """纯寄存器驱动当前拍对外握手信号，s_ready 绝不在组合逻辑上依赖下游 m_ready。"""
        s_ready = not self.skid_valid
        return s_ready, self.pipe_valid, self.pipe_data

    def step(self, s_valid, s_data, m_ready):
        """在时钟上升沿采样两端握手信号，推进主寄存器与防滑暂存槽状态并返回本拍输出。"""
        s_ready, m_valid, m_data = self.outputs()
        in_fire, out_fire = bool(s_valid) and s_ready, m_valid and bool(m_ready)
        if out_fire or not self.pipe_valid:
            if self.skid_valid:
                self.pipe_valid, self.pipe_data = True, self.skid_data
                self.skid_valid, self.skid_data = False, None
            else:
                self.pipe_valid, self.pipe_data = (True, s_data) if in_fire else (False, None)
        elif in_fire:
            self.skid_valid, self.skid_data = True, s_data
        return s_ready, m_valid, m_data


def simulate_axi_ooo_reads(requests, data_beats=2):
    """模拟 AXI4 读通道同 ARID 严格保序、异 ARID 乱序交织完成以消除慢速访问队头阻塞的时序。"""
    last_id_ready, candidates = {}, []
    for seq, (issue_cyc, arid, tag, mem_lat) in enumerate(requests):
        ordered_ready = max(issue_cyc + mem_lat, last_id_ready.get(arid, 0))
        last_id_ready[arid] = ordered_ready
        candidates.append((ordered_ready, seq, arid, tag))
    r_bus_free, completions = 0, []
    for ready_cyc, _, arid, tag in sorted(candidates):
        r_bus_free = max(r_bus_free, ready_cyc) + data_beats
        completions.append((tag, arid, r_bus_free))
    return completions


def eval_crossbar_bank_conflict(addr_batches, num_banks=8, line_shift=6, xor_hash=False):
    """核算交叉开关访问多体交叉存储的每拍并发授予数与体冲突率，对比取模交错与异或哈希映射。"""
    total_reqs, granted_reqs = 0, 0
    for addrs in addr_batches:
        hit_banks = set()
        for addr in addrs:
            line_idx = addr >> line_shift
            bank = ((line_idx ^ (line_idx >> 3)) % num_banks) if xor_hash else (line_idx % num_banks)
            hit_banks.add(bank)
        total_reqs += len(addrs)
        granted_reqs += len(hit_banks)
    conflict_rate = (total_reqs - granted_reqs) / total_reqs if total_reqs else 0.0
    avg_concurrency = granted_reqs / len(addr_batches) if addr_batches else 0.0
    return round(avg_concurrency, 3), round(conflict_rate, 4)


def simulate_soc_qos(total_cycles, rt_arrivals, bulk_rate=0.4, bucket_max=4.0, service_cycles=3):
    """模拟令牌桶限流配合实时高优抢占的片上服务质量调控，统计实时主设备最大排队等待周期。"""
    rt_set = set(rt_arrivals)
    rt_queue = []
    tokens = bucket_max
    port_busy = 0
    max_rt_wait = 0
    rt_served, bulk_served = 0, 0
    for cyc in range(total_cycles):
        if cyc in rt_set:
            rt_queue.append(cyc)
        tokens = min(bucket_max, tokens + bulk_rate)
        if port_busy > 0:
            port_busy -= 1
        if port_busy == 0:
            if rt_queue:
                arr = rt_queue.pop(0)
                max_rt_wait = max(max_rt_wait, cyc - arr)
                port_busy = service_cycles
                rt_served += 1
            elif tokens >= 1.0:
                tokens -= 1.0
                port_busy = service_cycles
                bulk_served += 1
    return max_rt_wait, rt_served, bulk_served


def calc_pcie_tlp_bandwidth(
    gt_per_s=32.0, lanes=16, encoding=(128, 130),
    payload_bytes=256, overhead_bytes=22, cpld_credits_bytes=None, rtt_ns=250.0,
):
    """核算 PCIe 物理层编码后带宽、事务层 TLP 净荷有效带宽及信用流控窗口限制下的非投递读吞吐。"""
    raw_gb_s = gt_per_s * (encoding[0] / encoding[1]) * lanes / 8.0
    posted_gb_s = raw_gb_s * (payload_bytes / (payload_bytes + overhead_bytes))
    eff_gb_s = (
        posted_gb_s if cpld_credits_bytes is None else min(posted_gb_s, cpld_credits_bytes / rtt_ns)
    )
    return round(raw_gb_s, 2), round(posted_gb_s, 2), round(eff_gb_s, 2)
