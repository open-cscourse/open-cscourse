"""3.6.2 RTL 设计与仿真调试 配套教学示意模型。

涵盖分层事件队列阻塞/非阻塞赋值调度、扩展指针同步 FIFO、跨时钟域格雷码防撕裂分析、
四值逻辑 RTL X 态乐观性与门级网表传播对比，以及结构化跨时钟域（CDC）静态规则检查。
"""


def simulate_event_queue_race(q_init, d_in, reverse_order=False):
    """模拟同一时钟上升沿下阻塞赋值（Active 区立即覆写）与非阻塞赋值（NBA 区统一提交）的行为差异。"""
    q_b, q_nb, nba = list(q_init), list(q_init), {}
    for pid in ([0, 1, 2] if not reverse_order else [2, 1, 0]):
        q_b[pid] = d_in if pid == 0 else q_b[pid - 1]
        nba[pid] = d_in if pid == 0 else q_nb[pid - 1]
    return tuple(q_b), (nba[0], nba[1], nba[2])


class SyncFifo:
    """采用扩展最高位（MSB）折返标志区分空满的参数化同步先进先出队列（FIFO）周期级模型。"""

    def __init__(self, addr_bits=2):
        self.addr_bits = addr_bits
        self.depth = 1 << addr_bits
        self.mask = (self.depth << 1) - 1
        self.mem = [None] * self.depth
        self.wptr = 0
        self.rptr = 0

    def is_empty(self):
        return self.wptr == self.rptr

    def is_full(self):
        return self.wptr == (self.rptr ^ self.depth)

    def step(self, push_valid, push_data, pop_ready):
        """在单拍时钟上升沿同步执行满空判定与读写指针推进，返回 (push_ready, pop_valid, pop_data)。"""
        push_ready = not self.is_full()
        pop_valid = not self.is_empty()
        pop_data = self.mem[self.rptr & (self.depth - 1)] if pop_valid else None
        if push_valid and push_ready:
            self.mem[self.wptr & (self.depth - 1)] = push_data
            self.wptr = (self.wptr + 1) & self.mask
        if pop_valid and pop_ready:
            self.rptr = (self.rptr + 1) & self.mask
        return push_ready, pop_valid, pop_data


def analyze_cdc_pointer_crossing(bits=4):
    """对比二进制计数器与格雷码指针在跨异步时钟域单步递增时的最大同时翻转位数与亚稳态撕裂伪值总数。"""
    modulus = 1 << bits
    bin_seq = list(range(modulus))
    gray_seq = [i ^ (i >> 1) for i in bin_seq]

    def scan_transitions(seq):
        max_flips, multi_bit_steps, phantom_states = 0, 0, 0
        for idx in range(modulus):
            v_old, v_new = seq[idx], seq[(idx + 1) % modulus]
            diff = v_old ^ v_new
            flips = bin(diff).count("1")
            max_flips = max(max_flips, flips)
            if flips > 1:
                multi_bit_steps += 1
                phantom_states += (1 << flips) - 2
        return max_flips, multi_bit_steps, phantom_states

    return {
        "binary": scan_transitions(bin_seq),
        "gray": scan_transitions(gray_seq),
    }


def logic4_not(x):
    return "1" if x == "0" else ("0" if x == "1" else "X")


def logic4_or(a, b):
    if a == "1" or b == "1":
        return "1"
    if a == "0" and b == "0":
        return "0"
    return "X"


def logic4_and(a, b):
    if a == "0" or b == "0":
        return "0"
    if a == "1" and b == "1":
        return "1"
    return "X"


def eval_x_optimism_rtl_vs_gate(sel, a, b):
    """对比四值逻辑下 RTL 条件分支（X 态乐观走假分支）与二选一门级多路器网表的输出差异。"""
    rtl_if_out = a if sel == "1" else b
    gate_mux_out = logic4_or(logic4_and(sel, a), logic4_and(logic4_not(sel), b))
    consensus_mux_out = logic4_or(gate_mux_out, logic4_and(a, b))
    return rtl_if_out, gate_mux_out, consensus_mux_out


def static_cdc_lint_check(crossings):
    """对跨时钟域路径执行结构化 CDC 静态规则检查，拦截缺同步器、同步前组合毛刺与多比特二进制直连。"""
    violations = []
    for name, src_clk, dst_clk, width, has_2ff, src_is_reg, encoding in crossings:
        if src_clk == dst_clk:
            continue
        if not has_2ff and encoding != "handshake":
            violations.append((name, "MISSING_SYNC"))
            continue
        if has_2ff and not src_is_reg:
            violations.append((name, "COMB_GLITCH_BEFORE_SYNC"))
        if width > 1 and encoding == "binary":
            violations.append((name, "MULTIBIT_BINARY_TEARING"))
    return violations
