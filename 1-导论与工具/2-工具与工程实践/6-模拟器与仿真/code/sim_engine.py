"""1.2.6 模拟器与仿真教学示意代码：RV32 功能解释器、基本块翻译与块链接、离散事件驱动 SoC 仿真及检查点预热采样评估。"""
import heapq
import math

PAGE_SHIFT = 12
PAGE_SIZE = 1 << PAGE_SHIFT  # 4096 字节稀疏页

# 极简 RV32I / RV32C 教学子集操作码常量
OP_IMM = 0x13     # ADDI
OP_REG = 0x33     # ADD
OP_LOAD = 0x03    # LW
OP_STORE = 0x23   # SW
OP_BRANCH = 0x63  # BNE
OP_SYSTEM = 0x73  # ECALL


def sign_extend(val, bits):
    """将 bits 位无符号整数按二进制补码符号扩展为 Python 有符号整数。"""
    sign_bit = 1 << (bits - 1)
    return (val & (sign_bit - 1)) - (val & sign_bit)


def encode_addi(rd, rs1, imm12):
    return ((imm12 & 0xFFF) << 20) | ((rs1 & 0x1F) << 15) | (0 << 12) | ((rd & 0x1F) << 7) | OP_IMM


def encode_add(rd, rs1, rs2):
    return ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | (0 << 12) | ((rd & 0x1F) << 7) | OP_REG


def encode_lw(rd, rs1, imm12):
    return ((imm12 & 0xFFF) << 20) | ((rs1 & 0x1F) << 15) | (2 << 12) | ((rd & 0x1F) << 7) | OP_LOAD


def encode_sw(rs2, rs1, imm12):
    imm = imm12 & 0xFFF
    hi, lo = (imm >> 5) & 0x7F, imm & 0x1F
    return (hi << 25) | ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | (2 << 12) | (lo << 7) | OP_STORE


def encode_bne(rs1, rs2, offset):
    imm = offset & 0x1FFF
    b12 = (imm >> 12) & 1
    b10_5 = (imm >> 5) & 0x3F
    b4_1 = (imm >> 1) & 0xF
    b11 = (imm >> 11) & 1
    return (b12 << 31) | (b10_5 << 25) | ((rs2 & 0x1F) << 20) | ((rs1 & 0x1F) << 15) | (1 << 12) | (b4_1 << 8) | (b11 << 7) | OP_BRANCH


def encode_ecall():
    return OP_SYSTEM


def encode_c_addi(rd, imm6):
    """编码 16 位压缩指令 C.ADDI rd, imm6（低两位为 0b01）。"""
    u = imm6 & 0x3F
    b5 = (u >> 5) & 1
    b4_0 = u & 0x1F
    return (0 << 13) | (b5 << 12) | ((rd & 0x1F) << 7) | (b4_0 << 2) | 0x01


class SparsePageMemory:
    """按 4 KiB 页懒分配的稀疏内存字典，同时支持外设物理地址区间 MMIO 回调。"""

    def __init__(self):
        self.pages = {}
        self.mmio_regions = []
        self.write_hooks = []

    def register_mmio(self, base, size, handler):
        self.mmio_regions.append((base, base + size, handler))

    def _find_mmio(self, addr):
        for lo, hi, handler in self.mmio_regions:
            if lo <= addr < hi:
                return handler, addr - lo
        return None, 0

    def read_u16(self, addr):
        page = self.pages.get(addr >> PAGE_SHIFT)
        if page is None:
            return 0
        off = addr & (PAGE_SIZE - 1)
        return page[off] | (page[off + 1] << 8)

    def store_u16(self, addr, val16):
        pno = addr >> PAGE_SHIFT
        page = self.pages.setdefault(pno, bytearray(PAGE_SIZE))
        off = addr & (PAGE_SIZE - 1)
        page[off] = val16 & 0xFF
        page[off + 1] = (val16 >> 8) & 0xFF
        for hook in self.write_hooks:
            hook(pno)

    def load_u32(self, addr):
        """读取 32 位小端序字，若命中外设地址区间则转发至 MMIO 读回调。"""
        handler, rel = self._find_mmio(addr)
        if handler is not None:
            return handler("R", rel, 0) & 0xFFFFFFFF
        lo = self.read_u16(addr)
        hi = self.read_u16(addr + 2)
        return (lo | (hi << 16)) & 0xFFFFFFFF

    def store_u32(self, addr, val32):
        """写入 32 位小端序字，命中外设区间走 MMIO 回调，普通内存按需建页。"""
        handler, rel = self._find_mmio(addr)
        if handler is not None:
            handler("W", rel, val32 & 0xFFFFFFFF)
            return
        self.store_u16(addr, val32 & 0xFFFF)
        self.store_u16(addr + 2, (val32 >> 16) & 0xFFFF)


def decode_one(mem, pc):
    """在 pc 处取指并译码一条 16 位压缩指令或 32 位标准指令，返回语义元组。"""
    low16 = mem.read_u16(pc)
    if (low16 & 0x3) != 0x3:  # 16 位压缩指令 C.ADDI
        rd = (low16 >> 7) & 0x1F
        imm6 = (((low16 >> 12) & 1) << 5) | ((low16 >> 2) & 0x1F)
        return ("ADDI", 2, rd, rd, 0, sign_extend(imm6, 6))
    inst = low16 | (mem.read_u16(pc + 2) << 16)
    op = inst & 0x7F
    rd, rs1, rs2 = (inst >> 7) & 0x1F, (inst >> 15) & 0x1F, (inst >> 20) & 0x1F
    if op == OP_IMM:
        return ("ADDI", 4, rd, rs1, 0, sign_extend(inst >> 20, 12))
    if op == OP_REG:
        return ("ADD", 4, rd, rs1, rs2, 0)
    if op == OP_LOAD:
        return ("LW", 4, rd, rs1, 0, sign_extend(inst >> 20, 12))
    if op == OP_STORE:
        imm_s = (((inst >> 25) & 0x7F) << 5) | ((inst >> 7) & 0x1F)
        return ("SW", 4, 0, rs1, rs2, sign_extend(imm_s, 12))
    if op == OP_BRANCH:
        imm_b = (
            (((inst >> 31) & 1) << 12)
            | (((inst >> 7) & 1) << 11)
            | (((inst >> 25) & 0x3F) << 5)
            | (((inst >> 8) & 0xF) << 1)
        )
        return ("BNE", 4, 0, rs1, rs2, sign_extend(imm_b, 13))
    if op == OP_SYSTEM:
        return ("ECALL", 4, 0, 0, 0, 0)
    raise ValueError(f"unsupported opcode {op:#x} at pc={pc:#x}")


class MiniRV32Sim:
    """极简 RV32I/C 指令集功能模拟器，支持用户态系统调用代理与全系统异常陷入两种模式。"""

    def __init__(self, mem=None, full_system=False, mtvec=0x8000):
        self.pc = 0
        self.regs = [0] * 32
        self.mem = mem if mem is not None else SparsePageMemory()
        self.full_system = full_system
        self.mtvec = mtvec
        self.mepc = 0
        self.priv = "U"
        self.halted = False
        self.out_stream = []
        self.inst_count = 0
        self.decode_count = 0

    def handle_ecall(self, inst_len):
        """处理 ecall 指令，用户态模式直接代理服务，全系统模式陷入 mtvec 特权入口。"""
        if self.full_system:
            self.mepc = self.pc
            self.priv = "M"
            self.pc = self.mtvec
            return
        sysno, arg0 = self.regs[17], self.regs[10]  # a7=x17, a0=x10
        if sysno == 1:
            self.out_stream.append(sign_extend(arg0, 32))
        elif sysno == 93:
            self.halted = True
        self.pc += inst_len

    def exec_decoded(self, tag, length, rd, rs1, rs2, imm):
        """执行已译码单条指令并强制维护 x0 恒为零的架构不变量。"""
        self.inst_count += 1
        if tag == "ADDI":
            self.regs[rd] = (self.regs[rs1] + imm) & 0xFFFFFFFF
            self.pc += length
        elif tag == "ADD":
            self.regs[rd] = (self.regs[rs1] + self.regs[rs2]) & 0xFFFFFFFF
            self.pc += length
        elif tag == "LW":
            addr = (self.regs[rs1] + imm) & 0xFFFFFFFF
            self.regs[rd] = self.mem.load_u32(addr)
            self.pc += length
        elif tag == "SW":
            addr = (self.regs[rs1] + imm) & 0xFFFFFFFF
            self.mem.store_u32(addr, self.regs[rs2])
            self.pc += length
        elif tag == "BNE":
            self.pc = (self.pc + imm) if self.regs[rs1] != self.regs[rs2] else (self.pc + length)
        elif tag == "ECALL":
            self.handle_ecall(length)
        self.regs[0] = 0

    def step_interpret(self):
        """逐条取指译码解释一步，每条动态指令均重新读取内存并执行位域译码。"""
        decoded = decode_one(self.mem, self.pc)
        self.decode_count += 1
        self.exec_decoded(*decoded)

    def run_interpret(self, max_steps=10000):
        while not self.halted and self.inst_count < max_steps:
            self.step_interpret()
        return self.inst_count


class TranslationBlock:
    """模拟动态二进制翻译代码缓存中的单个已编译基本块，支持块链接直接跳转指针。"""

    def __init__(self, start_pc, end_pc, body_ops, term_op):
        self.start_pc = start_pc
        self.end_pc = end_pc
        self.body_ops = body_ops
        self.term_op = term_op
        self.next_taken = None
        self.next_fall = None


class BlockCacheEngine:
    """基本块即时编译缓存与块链接（Block Chaining）引擎，支持自修改代码按页失效。"""

    def __init__(self, sim):
        self.sim = sim
        self.code_cache = {}
        self.page_to_pcs = {}
        self.cache_lookups = 0
        self.chained_jumps = 0
        self.sim.mem.write_hooks.append(self.invalidate_page)

    def invalidate_page(self, page_no):
        """目标代码页发生内存写入时，清空关联翻译块并解除块链接指针以保证一致性。"""
        stale_pcs = self.page_to_pcs.pop(page_no, None)
        if not stale_pcs:
            return
        for pc in stale_pcs:
            self.code_cache.pop(pc, None)
        for tb in self.code_cache.values():
            if tb.next_taken and tb.next_taken.start_pc in stale_pcs:
                tb.next_taken = None
            if tb.next_fall and tb.next_fall.start_pc in stale_pcs:
                tb.next_fall = None

    def translate_block(self, start_pc):
        """从单入口扫描至分支或系统调用，一次性译码构建基本块并填入代码缓存。"""
        cur_pc = start_pc
        body_ops = []
        while True:
            dec = decode_one(self.sim.mem, cur_pc)
            self.sim.decode_count += 1
            tag, length = dec[0], dec[1]
            self.page_to_pcs.setdefault(cur_pc >> PAGE_SHIFT, set()).add(start_pc)
            cur_pc += length
            if tag in ("BNE", "ECALL"):
                tb = TranslationBlock(start_pc, cur_pc, body_ops, dec)
                self.code_cache[start_pc] = tb
                return tb
            body_ops.append(dec)

    def run_dbt(self, max_blocks=10000):
        """依托代码缓存与块链接连续执行基本块，命中链接指针时跳过顶层哈希查找。"""
        tb = None
        for _ in range(max_blocks):
            if self.sim.halted:
                break
            if tb is None:
                self.cache_lookups += 1
                tb = self.code_cache.get(self.sim.pc) or self.translate_block(self.sim.pc)
            for op in tb.body_ops:
                self.sim.exec_decoded(*op)
            pre_pc = self.sim.pc
            self.sim.exec_decoded(*tb.term_op)
            if self.sim.halted or tb.term_op[0] == "ECALL":
                tb = None
                continue
            took_branch = self.sim.pc != (pre_pc + tb.term_op[1])
            nxt = tb.next_taken if took_branch else tb.next_fall
            if nxt is not None and nxt.start_pc == self.sim.pc:
                self.chained_jumps += 1
                tb = nxt
            else:
                target = self.code_cache.get(self.sim.pc)
                if target is not None:
                    if took_branch:
                        tb.next_taken = target
                    else:
                        tb.next_fall = target
                    self.chained_jumps += 1
                tb = target
        return self.sim.inst_count


class EventDrivenSoCSim:
    """面向异构片上系统（如 GVSoC）的最小堆离散事件驱动时序仿真器。"""

    def __init__(self):
        self.now = 0
        self._seq = 0
        self._queue = []
        self.bus_free_at = 0
        self.events_processed = 0
        self.trace = []

    def schedule(self, delay, callback):
        """向优先队列投递未来时刻 now + delay 触发的状态跃迁事件。"""
        self._seq += 1
        heapq.heappush(self._queue, (self.now + delay, self._seq, callback))

    def run_until_idle(self):
        """按时间戳单调弹出事件并直接跳至事件时刻，零开销跳过中间空闲周期。"""
        while self._queue:
            ts, _, callback = heapq.heappop(self._queue)
            self.now = ts
            self.events_processed += 1
            callback()
        return self.now

    def request_bus_transfer(self, tag, bytes_len, bw_bytes_per_cyc, on_done):
        """模拟共享片上互连总线仲裁与带宽耗时，若总线繁忙则自动顺延排队。"""
        xfer_cycles = math.ceil(bytes_len / bw_bytes_per_cyc)
        start_at = max(self.now, self.bus_free_at)
        stall = start_at - self.now
        finish_at = start_at + xfer_cycles
        self.bus_free_at = finish_at

        def _complete():
            self.trace.append((self.now, tag, stall))
            if on_done is not None:
                on_done()

        self.schedule(finish_at - self.now, _complete)


def compute_bbv_l1_dist(vec_a, vec_b):
    """计算两个归一化基本块执行频次向量（BBV）之间的曼哈顿距离。"""
    keys = set(vec_a) | set(vec_b)
    return sum(abs(vec_a.get(k, 0.0) - vec_b.get(k, 0.0)) for k in keys)


def measure_window_cpi(addrs, num_sets=16, warmup=0, measure=32, base_cyc=1, miss_pen=20):
    """从冷缓存状态出发先执行 warmup 步预热，再统计 measure 步测量窗口内的实测 CPI。"""
    cache_tags = [-1] * num_sets
    cycles = 0
    measured = 0
    for idx, addr in enumerate(addrs[: warmup + measure]):
        line = addr >> 6
        s_idx, tag = line % num_sets, line // num_sets
        hit = cache_tags[s_idx] == tag
        cache_tags[s_idx] = tag
        step_cyc = base_cyc if hit else (base_cyc + miss_pen)
        if idx >= warmup:
            cycles += step_cyc
            measured += 1
    return cycles / max(1, measured)


def estimate_sampled_cpi(rep_slices, num_sets=16, warmup=32, measure=32):
    """对聚类选出的代表性切片分别预热并测量 CPI，按阶段权重 w_k 加权还原全程序 CPI。"""
    est = 0.0
    for weight, slice_addrs in rep_slices:
        cpi_k = measure_window_cpi(slice_addrs, num_sets=num_sets, warmup=warmup, measure=measure)
        est += weight * cpi_k
    return round(est, 4)
