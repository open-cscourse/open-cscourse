"""1.2.4 调试配套教学示意代码，涵盖二分状态定位、影子内存消毒、软件断点闭环与分布式追踪溯源。"""

SHADOW_OK = 0
SHADOW_REDZONE = -1
SHADOW_FREED = -2


def bisect_first_infection(snapshots, invariant_fn):
    """沿执行快照序列二分检验状态不变量，返回首次违背不变量的步号与探测次数。"""
    assert invariant_fn(snapshots[0]), "起点状态必须满足不变量"
    assert not invariant_fn(snapshots[-1]), "终点状态必须已发生违背"
    lo, hi = 0, len(snapshots) - 1
    probes = 0
    while lo + 1 < hi:
        mid = (lo + hi) // 2
        probes += 1
        if invariant_fn(snapshots[mid]):
            lo = mid
        else:
            hi = mid
    return hi, probes


def delta_minimize_input(items, reproduces_failure_fn):
    """使用分块差分缩减算法将触发故障的输入列表裁剪为最小可复现子集。"""
    cur = list(items)
    n = 2
    while len(cur) >= 2:
        chunk_len = max(1, len(cur) // n)
        reduced = False
        for start in range(0, len(cur), chunk_len):
            complement = cur[:start] + cur[start + chunk_len :]
            if complement and reproduces_failure_fn(complement):
                cur = complement
                n = max(2, n - 1)
                reduced = True
                break
        if not reduced:
            if n >= len(cur):
                break
            n = min(len(cur), n * 2)
    return cur


class MiniASanAllocator:
    """模拟 AddressSanitizer 的 8 比 1 影子内存编码、两侧红区与释放隔离检测。"""

    def __init__(self, total_bytes=2048):
        assert total_bytes % 8 == 0
        self.mem = bytearray(total_bytes)
        self.shadow = [SHADOW_REDZONE] * (total_bytes >> 3)
        self.next_slot = 0
        self.records = {}

    def malloc(self, size):
        """分配带左右 8 字节红区的堆缓冲区，并按字节粒度填写影子状态。"""
        assert size > 0
        full_slots, rem = size >> 3, size & 7
        payload_slots = full_slots + (1 if rem > 0 else 0)
        left_slot = self.next_slot
        user_slot = left_slot + 1
        right_slot = user_slot + payload_slots
        assert right_slot < len(self.shadow), "模拟堆空间耗尽"
        self.shadow[left_slot] = SHADOW_REDZONE
        for i in range(full_slots):
            self.shadow[user_slot + i] = SHADOW_OK
        if rem > 0:
            self.shadow[user_slot + full_slots] = rem
        self.shadow[right_slot] = SHADOW_REDZONE
        self.next_slot = right_slot + 1
        user_addr = user_slot << 3
        self.records[user_addr] = (user_slot, payload_slots, size)
        return user_addr

    def free(self, user_addr):
        """将已释放载荷槽位全部毒化为隔离态，暂不回收地址以捕获悬垂指针读写。"""
        user_slot, payload_slots, _ = self.records[user_addr]
        for i in range(payload_slots):
            self.shadow[user_slot + i] = SHADOW_FREED

    def check_access(self, addr, size=1):
        """模拟编译期插入的访存前影子内存检查，返回访问结论与首个违规地址。"""
        for b_addr in range(addr, addr + size):
            slot, offset = b_addr >> 3, b_addr & 7
            if slot < 0 or slot >= len(self.shadow):
                return ("heap-buffer-overflow", b_addr)
            s = self.shadow[slot]
            if s == SHADOW_FREED:
                return ("heap-use-after-free", b_addr)
            if s == SHADOW_REDZONE or (s > 0 and offset >= s):
                return ("heap-buffer-overflow", b_addr)
        return ("ok", None)


class TraceeVM:
    """被调试的目标指令虚拟机，支持陷阱指令 TRAP 与硬件单步标志 single_step。"""

    def __init__(self, code):
        self.code = list(code)
        self.regs = {"acc": 0, "i": 0}
        self.pc = 0
        self.single_step = False
        self.halted = False

    def step_one(self):
        """取指执行单条指令；若命中 TRAP 则推进 PC 并返回断点陷入信号。"""
        insn = self.code[self.pc]
        op = insn[0]
        if op == "TRAP":
            self.pc += 1
            return "SIGTRAP_BP"
        if op == "MOV":
            self.regs[insn[1]] = insn[2]
            self.pc += 1
        elif op == "ADD":
            rhs = self.regs[insn[2]] if isinstance(insn[2], str) else insn[2]
            self.regs[insn[1]] += rhs
            self.pc += 1
        elif op == "JMP_LT":
            if self.regs[insn[1]] < insn[2]:
                self.pc = insn[3]
            else:
                self.pc += 1
        elif op == "HALT":
            self.halted = True
            return "HALT"
        if self.single_step:
            self.single_step = False
            return "SIGTRAP_STEP"
        return "RUNNING"

    def run_until_stop(self):
        """持续执行直至遇到断点陷阱、单步完成陷阱或正常停机。"""
        while not self.halted:
            sig = self.step_one()
            if sig != "RUNNING":
                return sig
        return "HALT"


class MiniTrapDebugger:
    """模拟基于指令覆写、PC 回退与单步重装的软件断点交互调试器。"""

    def __init__(self, vm):
        self.vm = vm
        self.breakpoints = {}
        self.rearm_addr = None

    def set_breakpoint(self, addr, cond_fn=None):
        """保存目标地址原指令并覆写为 TRAP 陷阱指令。"""
        if addr not in self.breakpoints:
            self.breakpoints[addr] = {"orig": self.vm.code[addr], "cond": cond_fn}
            self.vm.code[addr] = ("TRAP",)

    def _step_and_rearm(self):
        """单步执行已恢复的原指令，并在单步陷阱返回后重新写入 TRAP。"""
        addr = self.rearm_addr
        self.vm.single_step = True
        sig = self.vm.step_one()
        if addr in self.breakpoints and sig != "HALT":
            self.vm.code[addr] = ("TRAP",)
        self.rearm_addr = None
        return sig

    def continue_exec(self):
        """恢复目标运行；命中软件断点时回退 PC 并恢复原指令供检查。"""
        if self.rearm_addr is not None:
            if self._step_and_rearm() == "HALT":
                return ("EXITED", self.vm.pc)
        while True:
            sig = self.vm.run_until_stop()
            if sig == "HALT":
                return ("EXITED", self.vm.pc)
            if sig == "SIGTRAP_BP":
                hit_pc = self.vm.pc - 1
                self.vm.pc = hit_pc
                bp = self.breakpoints[hit_pc]
                self.vm.code[hit_pc] = bp["orig"]
                self.rearm_addr = hit_pc
                if bp["cond"] is None or bp["cond"](self.vm):
                    return ("BREAKPOINT", hit_pc)
                if self._step_and_rearm() == "HALT":
                    return ("EXITED", self.vm.pc)


def locate_trace_root_cause(spans, target_trace_id):
    """按追踪号聚合跨节点事件，依据逻辑时钟还原因果序并定位最深层首发错误跨度。"""
    matched = [s for s in spans if s["trace_id"] == target_trace_id]
    ordered = sorted(matched, key=lambda s: (s["lamport_ts"], s["span_id"]))
    failed_children = {
        s["parent_id"] for s in ordered if s["status"] == "ERROR" and s["parent_id"]
    }
    leaf_errors = [
        s for s in ordered
        if s["status"] == "ERROR" and s["span_id"] not in failed_children
    ]
    root_err = leaf_errors[0] if leaf_errors else None
    return [s["span_id"] for s in ordered], root_err
