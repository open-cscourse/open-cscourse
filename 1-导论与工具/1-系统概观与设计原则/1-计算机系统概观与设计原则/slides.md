# 计算机系统概观与设计原则

## 本节逻辑脉络与核心问题

<!-- 大纲 计算起源与体系结构演进 -->

![](fig/roadmap.svg){width=74%}

现代系统用百亿晶体管与万卡集群支撑复杂计算。本节依次剖析存储程序与算力演进、软硬件抽象沙漏与核心定律、复杂性控制与端到端原则以及三大物理原语与命名间接层。

## 存储程序原理与七十余年算力演进

![](fig/evolution_timeline.svg){width=75%}

通用图灵机与冯·诺依曼存储程序结构将切换任务从重插线缆变为改写内存；登纳德缩放于 2005 年前后终结后，算力增长从单核提频依次转向同构多核与异构 AI 加速集群。

## 指令与数据共用线性内存的解释循环

::: {.并排 left=56%}
```python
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
```

```python
def run_stored_program(mem, entry_pc=0, max_steps=500):
    """在指令与数据共用的线性内存 mem 上循环推进单步解释直至停机。"""
    pc, acc = entry_pc, 0
    for steps in range(1, max_steps + 1):
        pc, acc, halted = step_inst(mem, pc, acc)
        if halted:
            return acc, steps
    raise RuntimeError("exceeded max_steps")
```
:::

同一数组 `mem` 中的 16 位整数按 `pc` 取出时译码为指令，按 `addr` 寻址时读写为数据，由此奠定编译器、链接器与即时代码生成的硬件根基。

## 软硬件抽象沙漏栈与访存延迟跨度

<!-- 大纲 抽象层次栈与核心系统定律 -->

![](fig/abstraction_hourglass.svg){width=70%}

每一层机器用下层多步解释本层一步，指令集窄腰保障跨代兼容；由于寄存器至广域网横跨八个数量级延迟，有限位宽、缓存未命中与缺页会穿透接口引发抽象泄漏。

## 局部性泄漏放大与阿姆达尔定律上界

::: {.并排 left=54%}
```python
def amdahl_speedup(frac_enhanced, sub_speedup):
    """按阿姆达尔定律计算局部加速 sub_speedup 倍后的系统整体加速比与理论上界。"""
    if not (0.0 <= frac_enhanced <= 1.0) or sub_speedup <= 0.0:
        raise ValueError("invalid fraction or speedup")
    overall = 1.0 / ((1.0 - frac_enhanced) + frac_enhanced / sub_speedup)
    ceiling = float("inf") if frac_enhanced == 1.0 else 1.0 / (1.0 - frac_enhanced)
    return round(overall, 4), round(ceiling, 4)
```

```python
def avg_access_time_ns(hit_rate, hit_ns, miss_penalty_ns):
    """计算单级缓存命中率为 hit_rate 时的平均访存延迟（纳秒）。"""
    return hit_ns + (1.0 - hit_rate) * miss_penalty_ns
```
:::

整体加速比 $S_{\text{total}} = \frac{1}{(1-f)+f/s}$ 受制于未加速比例 $1-f$（$90\%$ 部分提速百倍整体仅快约 $9.17$ 倍）；一级缓存命中率从 $99\%$ 降至 $90\%$ 会令平均延迟恶化 $5.5$ 倍。

## 模块化强制隔离与端到端系统设计论点

<!-- 大纲 复杂性控制与工程设计原则 -->

![](fig/complexity_e2e.svg){width=73%}

模块化与分层斩断平方级耦合边，特权级地址空间与跨机消息以越界延迟换取强故障隔离；端到端论点将完整正确性交由源宿应用端点兜底，底层专注轻量常见路径加速。

## 三大基本物理原语与命名晚绑定间接层

<!-- 大纲 物理原语与命名间接寻址 -->

![](fig/naming_indirection.svg){width=73%}

一切系统皆由解释器、存储器与通信链路组合而成；将逻辑名称经句柄到物理槽位的翻译推迟至运行期查表，使“用什么名字”与“放哪块硬件”彻底解耦。

## 旁路快表加速寻址与透明物理热迁移

::: {.并排 left=50%}
```python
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
```

```python
    def migrate(self, handle, new_slot):
        """将句柄对应的数据透明迁移至新物理槽位并刷新关联快表项，上层名称无需改动。"""
        old_slot = self.handle_to_slot[handle]
        self.phys_storage[new_slot] = self.phys_storage.pop(old_slot)
        self.ref_count[new_slot] = self.ref_count.pop(old_slot)
        self.handle_to_slot[handle] = new_slot
        for k, cached_slot in list(self.fast_cache.items()):
            if cached_slot == old_slot:
                del self.fast_cache[k]
```
:::

旁路快表缓存近期直达映射以省去多级查表开销；底层热迁移改写间接表时同步清除陈旧快表项，实现调用方零代码改动的无缝物理重定位。

## 依托间接层的写时复制共享与解耦更新

::: {.并排 left=48%}
```python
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
```

```python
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
```
:::

派生新实例时多句柄先零拷贝共享同一物理槽位并累加引用计数，直至某方实际执行写入才分配独立物理槽位，兼顾极速创建与写隔离安全。
