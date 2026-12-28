"""1.2.5 测试方法教学示意代码，涵盖覆盖率追踪、依赖隔离、性质收缩、灰盒模糊与处理器差分测试。"""
import random

MASK32 = 0xFFFFFFFF
TRAP_VECTOR = 0x100
CAUSE_DIV_ZERO = 11


class CoverageTracker:
    """追踪控制流图上的显式语句执行集合与布尔判定真假分支覆盖集合。"""

    def __init__(self, total_stmts, decision_names):
        self.total_stmts = total_stmts
        self.expected_branches = {(name, val) for name in decision_names for val in (True, False)}
        self.hit_stmts = set()
        self.hit_branches = set()

    def stmt(self, sid):
        self.hit_stmts.add(sid)

    def branch(self, name, cond):
        val = bool(cond)
        self.hit_branches.add((name, val))
        return val

    def summary(self):
        s_cov = len(self.hit_stmts) / self.total_stmts
        b_cov = len(self.hit_branches) / len(self.expected_branches)
        return round(s_cov, 4), round(b_cov, 4)


def compute_batch_quota(requests, limit, bonus, win, cov):
    """计算单窗口批处理配额，含隐式假分支与零窗口除零边界缺陷。"""
    cov.stmt(1)
    if cov.branch("cap", requests > limit):
        cov.stmt(2)
        requests = limit
    cov.stmt(3)
    if cov.branch("bonus", bonus and win > 0):
        cov.stmt(4)
        requests += 4
    cov.stmt(5)
    return requests // win


class StubClock:
    """返回受控固定时间戳的测试桩件，消除物理时钟跳变带来的非确定性。"""

    def __init__(self, fixed_sec):
        self.fixed_sec = fixed_sec

    def now(self):
        return self.fixed_sec


class MockAlertSink:
    """记录外部告警调用序列与载荷的模拟对象，供单元测试事后核验交互契约。"""

    def __init__(self):
        self.calls = []

    def send(self, tag, detail):
        self.calls.append((tag, detail))


def guard_window_traffic(count, max_qps, window_start, clock, alert_sink):
    """借助注入的时钟桩件与告警模拟对象执行纯确定性的速率阈值守卫。"""
    elapsed = max(1, clock.now() - window_start)
    qps = count / elapsed
    if qps > max_qps:
        alert_sink.send("OVERLOAD", round(qps, 2))
        return False
    return True


def rle_encode_buggy(items):
    """游程编码示意，连续元素超 8 个时静默截断。"""
    if not items:
        return []
    out = []
    cur, run = items[0], 1
    for x in items[1:]:
        if x == cur:
            run += 1
        else:
            out.append((min(run, 8), cur))
            cur, run = x, 1
    out.append((min(run, 8), cur))
    return out


def rle_decode(pairs):
    """将游程编码对列表还原为原始序列。"""
    out = []
    for count, sym in pairs:
        out.extend([sym] * count)
    return out


def shrink_counterexample(seq, is_valid):
    """对违反不变量性质的失败序列执行结构化贪心收缩，收敛至极小反例。"""
    cur = list(seq)
    changed = True
    while changed:
        changed = False
        step = max(1, len(cur) // 2)
        while step >= 1:
            idx = 0
            while idx + step <= len(cur):
                cand = cur[:idx] + cur[idx + step:]
                if not is_valid(cand):
                    cur = cand
                    changed = True
                    break
                idx += 1
            if changed:
                break
            step //= 2
        for i, val in enumerate(cur):
            if val > 0:
                cand = cur[:i] + [0] + cur[i + 1:]
                if not is_valid(cand):
                    cur = cand
                    changed = True
                    break
    return cur


def parse_frame_instrumented(buf):
    """带基本块转移边命中桶插桩的五层帧头解析器，深层分支藏有越界缺陷。"""
    edges = set()
    prev_bb = 0x11

    def enter(curr_bb, bucket=1):
        nonlocal prev_bb
        edges.add(((prev_bb >> 1) ^ curr_bb, bucket))
        prev_bb = curr_bb

    if len(buf) < 5:
        enter(0xE1)
        return False, frozenset(edges)
    if buf[0] == 0x4F:
        enter(0x29)
        if buf[1] == 0x43:
            enter(0x53)
            if buf[2] == 0x02:
                enter(0x97)
                if buf[3] == 0x04:
                    enter(0xC5, min(4, len(buf) - 4))
                    if buf[4] == 0xFF:
                        enter(0xF1)
                        raise ValueError("frame_checksum_overflow")
    enter(0xE9)
    return True, frozenset(edges)


def coverage_guided_fuzz(seed_bytes, budget, rng):
    """基于边覆盖位图反馈的灰盒变异模糊测试循环。"""
    corpus = [bytearray(seed_bytes)]
    seen_edges = set()
    for step in range(1, budget + 1):
        parent = corpus[-1] if rng.random() < 0.7 else rng.choice(corpus)
        child = bytearray(parent)
        child[rng.randrange(len(child))] = rng.randrange(256)
        try:
            _, edges = parse_frame_instrumented(child)
        except ValueError as exc:
            return bytes(child), step, len(seen_edges) + 1, str(exc)
        if not edges.issubset(seen_edges):
            seen_edges.update(edges)
            corpus.append(child)
    return None, budget, len(seen_edges), ""


class GoldenISASim:
    """严格按指令集手册串行单步解释的黄金参考模型。"""

    def __init__(self, prog):
        self.prog = prog
        self.pc = 0
        self.regs = [0] * 8
        self.mepc = 0
        self.mcause = 0
        self.dmem = {}

    def step(self):
        inst = self.prog[self.pc // 4]
        op = inst[0]
        cur_pc = self.pc
        wb_rd, wb_val, mem_w = 0, 0, None
        next_pc = cur_pc + 4
        if op == "ADDI":
            _, rd, rs1, imm = inst
            wb_rd, wb_val = rd, (self.regs[rs1] + imm) & MASK32
        elif op in ("ADD", "SUB"):
            _, rd, rs1, rs2 = inst
            a, b = self.regs[rs1], self.regs[rs2]
            wb_rd, wb_val = rd, ((a + b) if op == "ADD" else (a - b)) & MASK32
        elif op == "DIV":
            _, rd, rs1, rs2 = inst
            if self.regs[rs2] == 0:
                self.mepc = cur_pc
                self.mcause = CAUSE_DIV_ZERO
                next_pc = TRAP_VECTOR
            else:
                wb_rd, wb_val = rd, (self.regs[rs1] // self.regs[rs2]) & MASK32
        elif op == "SW":
            _, rs2, rs1, off = inst
            addr = (self.regs[rs1] + off) & MASK32
            self.dmem[addr] = self.regs[rs2]
            mem_w = (addr, self.regs[rs2])
        if wb_rd != 0:
            self.regs[wb_rd] = wb_val
        else:
            wb_val = 0
        self.pc = next_pc
        return (cur_pc, wb_rd, wb_val, self.mepc, self.mcause, mem_w)


class PipelineDUT:
    """带旁路转发网络与异常冲刷逻辑的流水线待测模型，可注入典型硬件缺陷。"""

    def __init__(self, prog, bug_mode=None):
        self.prog = prog
        self.bug_mode = bug_mode
        self.pc = 0
        self.regs = [0] * 8
        self.mepc = 0
        self.mcause = 0
        self.dmem = {}
        self.pipe_mem = (0, 0)  # 上一拍刚算出、尚在访存级的 (rd, val)
        self.pipe_wb = (0, 0)   # 上两拍算出、尚在写回级的 (rd, val)

    def _read_op(self, rs):
        if rs == 0:
            return 0
        mem_rd, mem_val = self.pipe_mem
        wb_rd, wb_val = self.pipe_wb
        if self.bug_mode == "bypass_priority":
            if wb_rd == rs:
                return wb_val
            if mem_rd == rs:
                return mem_val
        else:
            if mem_rd == rs:
                return mem_val
            if wb_rd == rs:
                return wb_val
        return self.regs[rs]

    def step(self):
        inst = self.prog[self.pc // 4]
        op = inst[0]
        cur_pc = self.pc
        wb_rd, wb_val, mem_w = 0, 0, None
        next_pc = cur_pc + 4
        if op == "ADDI":
            _, rd, rs1, imm = inst
            wb_rd, wb_val = rd, (self._read_op(rs1) + imm) & MASK32
        elif op in ("ADD", "SUB"):
            _, rd, rs1, rs2 = inst
            a, b = self._read_op(rs1), self._read_op(rs2)
            wb_rd, wb_val = rd, ((a + b) if op == "ADD" else (a - b)) & MASK32
        elif op == "DIV":
            _, rd, rs1, rs2 = inst
            b = self._read_op(rs2)
            if b == 0:
                self.mepc = cur_pc
                self.mcause = CAUSE_DIV_ZERO
                next_pc = TRAP_VECTOR
                if self.bug_mode == "imprecise_trap":
                    wb_rd, wb_val = rd, MASK32  # 异常陷入时漏关写使能，污染目的寄存器
            else:
                wb_rd, wb_val = rd, (self._read_op(rs1) // b) & MASK32
        elif op == "SW":
            _, rs2, rs1, off = inst
            addr = (self._read_op(rs1) + off) & MASK32
            val = self._read_op(rs2)
            self.dmem[addr] = val
            mem_w = (addr, val)
        if wb_rd == 0:
            wb_val = 0
        # 推进写回级归档至架构寄存器堆，并将当前结果压入流水线旁路队列
        old_wb_rd, old_wb_val = self.pipe_wb
        if old_wb_rd != 0:
            self.regs[old_wb_rd] = old_wb_val
        self.pipe_wb = self.pipe_mem
        self.pipe_mem = (wb_rd, wb_val) if next_pc != TRAP_VECTOR else (0, 0)
        self.pc = next_pc
        return (cur_pc, wb_rd, wb_val, self.mepc, self.mcause, mem_w)


def gen_constrained_program(rng, length=24):
    """生成高寄存器重叠度的受约束随机指令流，密集激发写后读旁路冒险与异常边界。"""
    hot_regs = (1, 2, 3)
    prog = [("ADDI", r, 0, rng.randint(1, 15)) for r in hot_regs]
    while len(prog) < length:
        kind = rng.choices(("ADDI", "ADD", "SUB", "DIV", "SW"), weights=(3, 4, 3, 2, 2))[0]
        rd = rng.choice(hot_regs)
        rs1 = rng.choice(hot_regs)
        rs2 = rng.choice((0, 1, 2, 3))
        if kind == "ADDI":
            prog.append(("ADDI", rd, rs1, rng.randint(1, 9)))
        elif kind == "SW":
            prog.append(("SW", rs2, 0, rng.choice((0, 4, 8, 12))))
        else:
            prog.append((kind, rd, rs1, rs2))
    return prog


def run_difftest(prog, bug_mode=None):
    """驱动黄金参考模型与流水线待测模型逐条提交锁步比对，失配时立即返回第一现场。"""
    golden = GoldenISASim(prog)
    dut = PipelineDUT(prog, bug_mode=bug_mode)
    fields = ("pc", "wb_rd", "wb_val", "mepc", "mcause", "mem_w")
    for idx in range(len(prog)):
        g_rec = golden.step()
        d_rec = dut.step()
        if g_rec != d_rec:
            diff_key = next(fields[i] for i in range(len(fields)) if g_rec[i] != d_rec[i])
            return False, idx, diff_key, g_rec, d_rec
        if g_rec[0] != golden.pc and golden.pc == TRAP_VECTOR:
            break
    return True, len(prog), "", None, None
