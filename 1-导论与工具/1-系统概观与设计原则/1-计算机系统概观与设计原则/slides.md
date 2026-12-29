# 计算机系统概观与设计原则

## 从终端命令到硅片翻转的跨层抽象栈

<!-- 大纲 跨层抽象与存储程序演进 -->

![](fig/abstraction_stack.svg){width=64%}

计算机系统由逐层嵌套的抽象机器构成，指令集架构与设备执行契约充当承上启下的软硬件沙漏窄腰。上层一条原子语句向下展开为万千次门电路翻转，底层物理延迟与故障边界也会穿透接口向上塑造系统性能。

## 存储程序原理与离散状态机闭环

![](fig/state_machine_step.svg){width=64%}

通用图灵机揭示了程序与数据的数学同构性，数字系统则在时钟或事件驱动下按状态转换函数完成离散状态跃迁。冯·诺依曼存储程序结构将指令与数据同置于单一线性编址内存，使切换计算任务简化为改写内存字节流。

## 指令与数据共用线性内存的解释循环

::: {.并排 left=55%}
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

同一线性数组 `mem` 中的 16 位整数按 `pc` 取出时高 4 位译为操作码、低 12 位译为地址，在执行阶段按 `mem[addr]` 寻址时又直接作为普通整数参与算术读写。这一指令与数据同构机制奠定了现代编译器、链接器以及运行期即时编译动态生成机器码的底层根基。
:::

## 三代算力演进与全书软硬件协同版图

![](fig/system_panorama.svg){width=64%}

2005 年前后登纳德缩放终结令单核主频受限于 3 至 5 GHz 功耗墙，推动处理器转向同构多核与深层片上缓存。2012 年以来深度学习算力增速远超工艺微缩，催生以张量阵列、高带宽 HBM 与万卡高速互连为核心的软硬件协同架构。

## 八数量级物理延迟阶梯与抽象泄漏

<!-- 大纲 延迟阶梯与核心设计母题 -->

![](fig/latency_ladder.svg){width=64%}

从亚纳秒级寄存器与一级缓存、百纳秒级主存 DRAM 到微秒级闪存与百毫秒级跨洋网络，物理延迟横跨八个数量级。有限比特位宽、缓存空间局部性缺失与虚拟内存缺页异常会穿透窄接口契约，在性能与数值边界上引发抽象泄漏。

## 阿姆达尔常见情况优先与核心设计母题

![](fig/design_motifs.svg){width=64%}

局部加速对总吞吐的贡献受限于未加速部分占比，占比 90% 的矩阵乘提速百倍后系统整体仅加速约 9.17 倍且受限于 10 倍上界。流水并行扩展、局部性缓存与推测执行以及受控冗余容错共同构成了贯穿各层软硬件的核心设计母题。

## 局部性延迟放大与阿姆达尔上界核算

::: {.并排 left=55%}
```python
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
```

整体加速比 $S_{\text{total}} = 1 / ((1-f)+f/s)$ 受限于未优化比例 $1-f$，要求在加速核心矩阵算子的同时通过算子融合削减剩余访存开销。当一级缓存命中耗时 1 ns、主存缺失惩罚 100 ns 时，命中率从 99% 滑落至 90% 会使平均访存延迟从 2 ns 恶化至 11 ns。
:::

## 模块化强制隔离边界与端到端原则

<!-- 大纲 复杂性隔离与命名间接层 -->

![](fig/modularity_e2e.svg){width=64%}

模块化与分层斩断组件间的平方级耦合边，MMU 页表进程与跨机 RPC 以百纳秒至毫秒级越界开销换取严格的故障隔离边界。端到端原则将依赖完整语义的最终正确性交由源宿应用端点兜底，底层网络专注轻量化的常见路径性能加速。

## 物理系统三原语与命名晚绑定间接层

![](fig/indirection_cow.svg){width=64%}

一切计算系统均可还原为变换状态的解释器、跨时间驻留状态的存储器以及跨空间传递比特流的通信链路三类物理原语。将逻辑名称经句柄到物理槽位的解析推迟至运行期动态查表，使上层逻辑引用与底层硬件几何位置彻底解耦。

## 旁路快表加速寻址与透明物理热迁移

::: {.并排 left=55%}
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

旁路快表 `fast_cache` 缓存近期名称直达物理槽位的扁平映射，省去高频读取路径上的多级间接表遍历开销。底层执行 `migrate` 将句柄数据热迁移至新卡显存槽位时同步驱逐关联陈旧快表项，实现调用方零代码改动的透明硬件重定位。
:::

## 依托间接层的写时复制共享与解耦更新

::: {.并排 left=55%}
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

派生新实例时新老逻辑句柄先零拷贝指向同一物理槽位并递增引用计数 `ref_count`，避免瞬时复制庞大底层权重。仅当某一方调用 `write` 发起修改且检测到 `ref_count > 1` 时才动态分配独立物理槽位并改绑句柄，兼顾极速克隆与强写隔离。
:::
