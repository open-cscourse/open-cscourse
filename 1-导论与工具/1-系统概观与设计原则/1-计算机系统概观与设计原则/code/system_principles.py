"""1.1.1 计算机系统概观与设计原则配套教学模型。

涵盖三组核心系统机理：
1. 冯·诺依曼存储程序解释器（指令与数据同处单一线性内存，支持把指令字当作数据读写）。
2. 阿姆达尔定律加速上界与存储层次平均访存延迟（量化大概率事件优化与有漏洞的抽象）。
3. 多层命名、晚绑定间接表与旁路快表（支撑透明物理热迁移与写时复制共享）。
"""

OP_HALT = 0
OP_LOAD = 1
OP_ADD = 2
OP_STORE = 3
OP_SUB = 4
OP_JNZ = 5


def encode_inst(opcode, addr=0):
    """将 4 位操作码与 12 位内存地址编码为单个 16 位整数指令字。"""
    return ((opcode & 0xF) << 12) | (addr & 0xFFF)


def step_inst(mem, pc, acc):
    """执行存储程序机器的原子一步，返回更新后的 (next_pc, next_acc, halted)。"""
    op, addr = (mem[pc] >> 12) & 0xF, mem[pc] & 0xFFF
    if op == OP_HALT:
        return pc + 1, acc, True
    if op in (OP_LOAD, OP_ADD, OP_SUB):
        val = mem[addr] if op == OP_LOAD else (acc + mem[addr] if op == OP_ADD else acc - mem[addr])
        return pc + 1, val, False
    if op == OP_STORE:
        mem[addr] = acc
    next_pc = addr if (op == OP_JNZ and acc != 0) else pc + 1
    return next_pc, acc, False


def run_stored_program(mem, entry_pc=0, max_steps=500):
    """在指令与数据共用的线性内存 mem 上循环推进单步解释直至停机。"""
    pc, acc = entry_pc, 0
    for steps in range(1, max_steps + 1):
        pc, acc, halted = step_inst(mem, pc, acc)
        if halted:
            return acc, steps
    raise RuntimeError("exceeded max_steps")


def amdahl_speedup(frac_enhanced, sub_speedup):
    """按阿姆达尔定律计算局部加速 sub_speedup 倍后的系统整体加速比与理论上界。"""
    if not (0.0 <= frac_enhanced <= 1.0) or sub_speedup <= 0.0:
        raise ValueError("invalid fraction or speedup")
    overall = 1.0 / ((1.0 - frac_enhanced) + frac_enhanced / sub_speedup)
    ceiling = float("inf") if frac_enhanced == 1.0 else 1.0 / (1.0 - frac_enhanced)
    return round(overall, 4), round(ceiling, 4)


def avg_access_time_ns(hit_rate, hit_ns, miss_penalty_ns):
    """计算单级缓存命中率为 hit_rate 时的平均访存延迟（纳秒）。"""
    return hit_ns + (1.0 - hit_rate) * miss_penalty_ns


class IndirectionNamespace:
    """演示 Name -> Handle -> PhysicalSlot 晚绑定间接寻址、快表缓存与写时复制。"""

    def __init__(self):
        self.name_to_handle = {}
        self.handle_to_slot = {}
        self.phys_storage = {}
        self.ref_count = {}
        self.fast_cache = {}
        self.cache_hits = 0
        self.table_walks = 0
        self._next_id = 1

    def _alloc_id(self):
        val = self._next_id
        self._next_id += 1
        return val

    def bind(self, name, payload):
        """创建新对象并完成名称到逻辑句柄、逻辑句柄到物理槽位的两级绑定。"""
        handle = f"h{self._alloc_id()}"
        slot = f"slot_{self._alloc_id()}"
        self.name_to_handle[name] = handle
        self.handle_to_slot[handle] = slot
        self.phys_storage[slot] = payload
        self.ref_count[slot] = 1
        self.fast_cache.pop(name, None)
        return handle, slot

    def read(self, name):
        """优先查询旁路快表，未命中时经两级间接表解析至物理槽位读取数据。"""
        if name in self.fast_cache:
            self.cache_hits += 1
            slot = self.fast_cache[name]
        else:
            self.table_walks += 1
            handle = self.name_to_handle[name]
            slot = self.handle_to_slot[handle]
            self.fast_cache[name] = slot
        return self.phys_storage[slot]

    def migrate(self, handle, new_slot):
        """将句柄对应的数据透明迁移至新物理槽位并刷新关联快表项，上层名称无需改动。"""
        old_slot = self.handle_to_slot[handle]
        self.phys_storage[new_slot] = self.phys_storage.pop(old_slot)
        self.ref_count[new_slot] = self.ref_count.pop(old_slot)
        self.handle_to_slot[handle] = new_slot
        for k, cached_slot in list(self.fast_cache.items()):
            if cached_slot == old_slot:
                del self.fast_cache[k]

    def clone_cow(self, src_name, dst_name):
        """以写时复制方式令新名称共享同一物理槽位，避免立即复制底层数据。"""
        src_handle = self.name_to_handle[src_name]
        shared_slot = self.handle_to_slot[src_handle]
        dst_handle = f"h{self._alloc_id()}"
        self.name_to_handle[dst_name] = dst_handle
        self.handle_to_slot[dst_handle] = shared_slot
        self.ref_count[shared_slot] += 1
        self.fast_cache.pop(dst_name, None)
        return dst_handle

    def write(self, name, new_payload):
        """写入时若物理槽位被多句柄共享，则自动分配独立物理槽位完成解耦更新。"""
        handle = self.name_to_handle[name]
        slot = self.handle_to_slot[handle]
        if self.ref_count[slot] > 1:
            self.ref_count[slot] -= 1
            fresh_slot = f"slot_{self._alloc_id()}"
            self.handle_to_slot[handle] = fresh_slot
            self.phys_storage[fresh_slot] = new_payload
            self.ref_count[fresh_slot] = 1
            self.fast_cache[name] = fresh_slot
        else:
            self.phys_storage[slot] = new_payload
