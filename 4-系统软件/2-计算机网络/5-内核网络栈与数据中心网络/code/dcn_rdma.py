"""4.2.5 内核网络栈与数据中心网络配套教学示意与定量仿真模型。"""
import hashlib
import math


def per_packet_cpu_budget(line_rate_gbps, frame_bytes, cpu_ghz, cycles_per_pkt):
    """核算以太网线速包率、每包到达间隔及单核吞吐与所需核心数。"""
    wire_bytes = max(frame_bytes, 64) + 20  # 含 8B 前导码与 12B 帧间距
    line_mpps = (line_rate_gbps * 1e3) / (wire_bytes * 8.0)
    budget_ns = 1e3 / line_mpps
    core_mpps = (cpu_ghz * 1e3) / cycles_per_pkt
    needed_cores = math.ceil(line_mpps / core_mpps)
    return round(line_mpps, 2), round(budget_ns, 2), round(core_mpps, 2), needed_cores


class NapiPollSimulator:
    """模拟 Linux NAPI 硬中断屏蔽与软中断配额（budget）批量轮询状态机。"""

    def __init__(self, budget=64):
        self.budget = budget
        self.irq_enabled = True
        self.rx_ring = 0
        self.hard_irqs = 0
        self.polled_pkts = 0

    def on_dma_arrival(self, batch_pkts):
        """网卡 DMA 写入接收环，仅在硬中断开启时触发一次中断并随即屏蔽本队列中断。"""
        self.rx_ring += batch_pkts
        if self.irq_enabled:
            self.hard_irqs += 1
            self.irq_enabled = False

    def poll_step(self):
        """软中断按配额批量取包，队列排空且未满配额时重新开启硬中断。"""
        done = min(self.rx_ring, self.budget)
        self.rx_ring -= done
        self.polled_pkts += done
        if done < self.budget and self.rx_ring == 0:
            self.irq_enabled = True
        return done


def fat_tree_capacity(k, port_gbps):
    """计算三层 k 元胖树拓扑的商用交换机总数、最大无阻塞主机数与全对分带宽（Tbps）。"""
    if k < 2 or k % 2 != 0:
        raise ValueError("k must be a positive even integer")
    num_switches = (5 * k * k) // 4
    max_hosts = (k ** 3) // 4
    bisection_tbps = ((max_hosts // 2) * port_gbps) / 1000.0
    return num_switches, max_hosts, round(bisection_tbps, 3)


def compare_ecmp_and_adaptive(flows, num_spines):
    """对比静态五元组 ECMP 哈希与负载感知自适应选路在各脊链路上的峰值负载（Gbps）。"""
    ecmp_loads = [0.0] * num_spines
    adapt_loads = [0.0] * num_spines
    for five_tuple, rate_gbps in flows:
        h = int.from_bytes(hashlib.md5(repr(five_tuple).encode()).digest()[:4], "big")
        ecmp_loads[h % num_spines] += rate_gbps
        lightest = min(range(num_spines), key=lambda i: adapt_loads[i])
        adapt_loads[lightest] += rate_gbps
    return round(max(ecmp_loads), 2), round(max(adapt_loads), 2)


def dctcp_update_window(cwnd, alpha, marked_pkts, total_pkts, g=1.0 / 16.0):
    """按本轮 ECN 标记比例更新 DCTCP 拥塞估计因子 alpha 并平滑缩放拥塞窗口。"""
    frac = marked_pkts / max(total_pkts, 1)
    new_alpha = (1.0 - g) * alpha + g * frac
    if marked_pkts > 0:
        new_cwnd = max(2.0, cwnd * (1.0 - new_alpha / 2.0))
    else:
        new_cwnd = cwnd + 1.0
    return round(new_cwnd, 4), round(new_alpha, 4)


def simulate_incast_queue(num_flows, rounds, link_cap_pkts, buf_cap_pkts, ecn_k, use_dctcp):
    """对比多对一同步扇入在浅缓冲交换机下传统丢包腰斩与 DCTCP 浅阈值 ECN 控队列效果。"""
    cwnds = [float(link_cap_pkts) / num_flows] * num_flows
    alphas = [0.25] * num_flows
    q_len = 0.0
    total_drops = 0
    peak_q = 0.0
    delivered = 0.0
    for _ in range(rounds):
        offered = sum(cwnds)
        room = max(0.0, buf_cap_pkts + link_cap_pkts - q_len)
        accepted = min(offered, room)
        drops = max(0.0, offered - accepted)
        total_drops += int(round(drops))
        q_arrival = q_len + accepted
        served = min(q_arrival, float(link_cap_pkts))
        delivered += served
        q_len = q_arrival - served
        peak_q = max(peak_q, q_len)
        for i in range(num_flows):
            if use_dctcp:
                if drops > 0:
                    cwnds[i], alphas[i] = max(2.0, cwnds[i] * 0.5), 1.0
                else:
                    over = max(0.0, q_len - ecn_k)
                    marked_ratio = min(1.0, over / max(q_len, 1.0)) if q_len > ecn_k else 0.0
                    tot = max(1, int(round(cwnds[i])))
                    mk = int(round(tot * marked_ratio))
                    cwnds[i], alphas[i] = dctcp_update_window(cwnds[i], alphas[i], mk, tot)
            else:
                cwnds[i] = max(2.0, cwnds[i] * 0.5) if drops > 0 else cwnds[i] + 1.0
    util = delivered / (rounds * link_cap_pkts)
    return total_drops, round(peak_q, 2), round(util, 3)


class RdmaTargetNode:
    """模拟 RNIC 内存区域（MR）注册密钥边界硬件校验及双边与单边通信语义差异。"""

    def __init__(self):
        self.mrs = {}
        self.rq_wqes = []
        self.cpu_recv_cqes = 0

    def register_mr(self, pd, base_va, size, rkey):
        """钉住内存页并在网卡转换表登记虚拟基址、长度、保护域及远程密钥 rkey。"""
        self.mrs[rkey] = {"pd": pd, "va": base_va, "buf": bytearray(size)}

    def post_recv(self, rkey, offset, length):
        """由远端 CPU 预先向接收队列（RQ）投递接收描述符以承接双边 Send 消息。"""
        self.rq_wqes.append((rkey, offset, length))

    def handle_two_sided_send(self, payload):
        """处理双边 Send，消耗一条预投递 RQ 描述符并生成 CQE 通知远端 CPU。"""
        if not self.rq_wqes:
            raise RuntimeError("RNR NAK no pre-posted Recv WQE")
        rkey, offset, length = self.rq_wqes.pop(0)
        if len(payload) > length:
            raise ValueError("Send payload exceeds Recv WQE buffer")
        mr = self.mrs[rkey]
        mr["buf"][offset:offset + len(payload)] = payload
        self.cpu_recv_cqes += 1

    def rdma_write(self, remote_va, rkey, payload):
        """单边 RDMA Write，网卡硬件核验 rkey 与地址边界后直写内存，远端 CPU 零参与。"""
        mr = self.mrs.get(rkey)
        if mr is None:
            raise PermissionError("Remote access error invalid rkey")
        offset = remote_va - mr["va"]
        if offset < 0 or offset + len(payload) > len(mr["buf"]):
            raise PermissionError("Remote access error VA out of MR bounds")
        mr["buf"][offset:offset + len(payload)] = payload

    def rdma_read(self, remote_va, rkey, length):
        """单边 RDMA Read，网卡硬件核验 rkey 与边界后直接读取字节并返回，远端 CPU 零参与。"""
        mr = self.mrs.get(rkey)
        if mr is None:
            raise PermissionError("Remote access error invalid rkey")
        offset = remote_va - mr["va"]
        if offset < 0 or offset + length > len(mr["buf"]):
            raise PermissionError("Remote access error VA out of MR bounds")
        return bytes(mr["buf"][offset:offset + length])


class DcqcnRateController:
    """模拟 RoCEv2 源端网卡（RP）依据 CNP 拥塞通知分组动态升降发送速率的状态机。"""

    def __init__(self, line_gbps=100.0, g=1.0 / 16.0, ai_gbps=5.0):
        self.line_gbps = line_gbps
        self.cur_gbps = line_gbps
        self.target_gbps = line_gbps
        self.alpha = 1.0  # DCQCN 规范初始置 1 以抑制满线速起跑微突发
        self.g = g
        self.ai_gbps = ai_gbps

    def step(self, cnp_received):
        """收到 CNP 时按 alpha 乘法降速，无 CNP 周期衰减 alpha 并向目标线速平滑恢复。"""
        if cnp_received:
            self.target_gbps = self.cur_gbps
            self.alpha = (1.0 - self.g) * self.alpha + self.g
            self.cur_gbps = max(1.0, self.cur_gbps * (1.0 - self.alpha / 2.0))
        else:
            self.alpha = (1.0 - self.g) * self.alpha
            self.target_gbps = min(self.line_gbps, self.target_gbps + self.ai_gbps)
            self.cur_gbps = min(self.line_gbps, 0.5 * (self.cur_gbps + self.target_gbps))
        return round(self.cur_gbps, 3)


def simulate_rocev2_pfc_dcqcn(steps, num_senders, line_gbps, ecn_k_kb, pfc_xoff_kb, pfc_xon_kb, enable_dcqcn):
    """对比启用或关闭 DCQCN 时 RoCEv2 交换机缓冲水位、PFC 暂停触发次数与零丢包特性。"""
    rps = [DcqcnRateController(line_gbps=line_gbps) for _ in range(num_senders)]
    q_kb = 0.0
    paused = False
    pfc_triggers = 0
    cnp_count = 0
    dt_us = 10.0  # 每步 10 微秒，100 Gbps 每步排空 125 KB
    drain_kb = (line_gbps * dt_us) / 8.0
    for _ in range(steps):
        if paused:
            in_kb = 0.0
        else:
            in_kb = sum((rp.cur_gbps * dt_us) / 8.0 for rp in rps)
        q_kb = max(0.0, q_kb + in_kb - drain_kb)
        if not paused and q_kb >= pfc_xoff_kb:
            paused = True
            pfc_triggers += 1
        elif paused and q_kb <= pfc_xon_kb:
            paused = False
        ecn_marked = q_kb > ecn_k_kb
        if enable_dcqcn:
            if ecn_marked:
                cnp_count += num_senders
            for rp in rps:
                rp.step(cnp_received=ecn_marked)
    return pfc_triggers, cnp_count, round(q_kb, 2)
