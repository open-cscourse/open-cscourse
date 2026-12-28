# RTL 设计与仿真调试

## 本节逻辑脉络与核心问题

<!-- 大纲 可综合编码与通用部件 -->

![](fig/roadmap.svg){width=73%}

跨越软件文本与硬件电路鸿沟，依次探讨可综合编码与跨域部件、工艺单元包装与软硬核集成、仿真事件队列与编译引擎及门级后仿真。

## 可综合编码铁律与格雷码异步队列

![](fig/rtl_cdc_fifo.svg){width=69%}

组合块用 `=` 配全分支默认值防意外锁存器，时序块用 `<=` 防竞态；复位同步释放防恢复违例，格雷码单比特翻转根除跨时钟域撕裂。

## 扩展指针同步队列满空判定

```python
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
```

读写指针各扩展一位最高有效位充当折返标志，全位相等判空、低位相等且最高位相反判满，零槽位浪费衔接双向有效就绪弹性流控。

## 跨时钟域二进制撕裂与格雷码防伪值

```python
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
```

`4` 位二进制指针循环递增有 `8` 步多位同翻，累计暴露 `48` 个亚稳态撕裂伪值；格雷码每次仅单比特跳变，将撕裂伪值彻底清零。

## 标准门控时钟、存储包装与软硬核集成

<!-- 大纲 工艺封装与软硬核集成 -->

![](fig/icg_sram_ip.svg){width=69%}

严禁手写与门拼凑门控时钟，须调含低电平锁存器的标准 `ICG` 滤除毛刺；`SRAM` 包装层平滑切换行为数组与硬宏，经标准总线集成软硬核。

## 分层事件调度队列与编译型仿真加速

<!-- 大纲 仿真队列与编译型引擎 -->

![](fig/sim_event_verilator.svg){width=69%}

分层事件队列隔离主动求值与非阻塞写回；四值事件驱动引擎精于追踪未知态与门延迟，Verilator 静态拓扑排序直译 C++ 提速百倍。

## 分层事件队列消除非阻塞赋值竞态

```python
def simulate_event_queue_race(q_init, d_in, reverse_order=False):
    """模拟同一时钟上升沿下阻塞赋值（Active 区立即覆写）与非阻塞赋值（NBA 区统一提交）的行为差异。"""
    q_b, q_nb, nba = list(q_init), list(q_init), {}
    for pid in ([0, 1, 2] if not reverse_order else [2, 1, 0]):
        q_b[pid] = d_in if pid == 0 else q_b[pid - 1]
        nba[pid] = d_in if pid == 0 else q_nb[pid - 1]
    return tuple(q_b), (nba[0], nba[1], nba[2])
```

三级移位器误用阻塞赋值时，正向调度单拍穿透成 `(99, 99, 99)` 而逆向为 `(99, 10, 20)`；非阻塞赋值经 `NBA` 提交恒得 `(99, 10, 20)`。

## 协同接口、虚拟板卡与门级网表后仿真

<!-- 大纲 协同调测与网表后仿真 -->

![](fig/dpi_lint_gls.svg){width=69%}

经 `DPI-C` 实时对接指令集差分测试与 `NVBoard` 虚拟外设板卡；结合静态检查、零延时门级仿真与 `SDF` 反标后仿真筑牢流片签核防线。

## 结构化跨时钟域静态规则检查

```python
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
```

无需动态激励即可在网表拓扑上毫秒级穷举异频路径，精准拦截漏装双触发器、同步器前混入组合毛刺逻辑及多比特二进制直接打拍。

## 四值逻辑未知态乐观性与门级多路传播

```python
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
```

当 `sel` 未复位处于 `'X'` 且输入相异时，RTL `if` 乐观走假分支输出 `'0'` 掩盖故障，零延时门级网表严格传播 `'X'` 暴露漏复位源头。
