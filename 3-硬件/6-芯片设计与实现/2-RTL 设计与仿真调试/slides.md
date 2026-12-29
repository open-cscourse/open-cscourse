# RTL 设计与仿真调试

## 同步寄存器传输级范式与扩展指针队列
<!-- 大纲 可综合编码与跨域部件 -->

![](fig/sync_rtl_paradigm.svg){width=64%}

全片状态统一由边沿触发器在有效时钟沿并发锁存，相邻触发器之间仅由无反馈环路的纯组合逻辑云连接。参数化同步队列将读写指针各扩展一位最高有效位记录环形折返奇偶，实现零物理槽位浪费的满空判定。

## 意外透明锁存器、三段式状态机与复位同步

![](fig/latch_and_fsm.svg){width=64%}

组合块 `always_comb` 首行赋全分支默认值可根除透传毛刺的意外电平锁存器，时序块 `always_ff` 统一采用非阻塞赋值。三段式状态机将次态输出提前打拍滤除译码毛刺，异步复位同步释放链避免撤除边沿触发恢复违例。

## 扩展最高位折返指针的同步队列步进

::: {.并排 left=55%}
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
```

对深度为 $2^n$ 的环形缓冲器，读写指针 `wptr` 与 `rptr` 均扩展为 $(n + 1)$ 位，低 $n$ 位寻址物理存储槽位。全位相等代表同圈追平为空，低位相等而最高位相反代表写指针整整多绕一圈为满。
:::

## 跨时钟域双触发器同步链与格雷码异步队列

![](fig/cdc_gray_fifo.svg){width=64%}

异频时钟采样不可避免撞入建立保持禁区诱发亚稳态，接收域须部署两级紧邻触发器留出一整拍衰减窗口且源端严禁组合逻辑直驱。跨时钟域异步队列将读写指针转换为单步仅单比特翻转的格雷码后再同步比对。

## 二进制采样撕裂对比格雷码单比特翻转

::: {.并排 left=55%}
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

4 位二进制指针在 16 步循环递增中有 8 步发生多位同翻，全周期累计暴露 48 个亚稳态撕裂伪状态。改用异或变换生成的格雷码后单步最大翻转恒为 1 位，亚稳态仅落回旧值或新值，撕裂伪值彻底归零。
:::

## 标准门控时钟、存储包装与软硬核总线集成
<!-- 大纲 工艺封装与仿真引擎 -->

![](fig/icg_sram_ip.svg){width=64%}

严禁手写普通与门拼凑门控时钟，须通过 `icg_wrapper` 调用内置低电平透明锁存器的代工厂标准单元屏蔽高电平使能毛刺。大容量存储经 `sram_wrapper` 隔离行为数组与 6T 硬宏，软硬核模块统一挂接 AXI4 与 APB 标准总线。

## SystemVerilog 分层事件队列消除赋值竞态

![](fig/stratified_queue_nba.svg){width=64%}

仿真内核将同一离散时刻切分为主动事件区、非主动区、非阻塞赋值更新区与延后采样区按序排空。非阻塞赋值 `<=` 先在主动区读取沿前旧态求值，待进入 NBA 区再批量写回寄存器，使结果完全独立于进程调度次序。

## 阻塞赋值穿透竞态与非阻塞批量更新

::: {.并排 left=55%}
```python
def simulate_event_queue_race(q_init, d_in, reverse_order=False):
    """模拟同一时钟上升沿下阻塞赋值（Active 区立即覆写）与非阻塞赋值（NBA 区统一提交）的行为差异。"""
    q_b, q_nb, nba = list(q_init), list(q_init), {}
    for pid in ([0, 1, 2] if not reverse_order else [2, 1, 0]):
        q_b[pid] = d_in if pid == 0 else q_b[pid - 1]
        nba[pid] = d_in if pid == 0 else q_nb[pid - 1]
    return tuple(q_b), (nba[0], nba[1], nba[2])
```

三级移位器初态为 `(10, 20, 30)` 且输入 99 时，时序块误用阻塞赋值会导致正向调度单拍穿透成 `(99, 99, 99)` 而逆向调度为 `(99, 10, 20)`。规范改用非阻塞赋值后，正逆任意调度顺序均恒定输出硬件真实移位结果 `(99, 10, 20)`。
:::

## 四值事件驱动引擎对比二值静态拓扑编译

![](fig/event_vs_verilator.svg){width=64%}

四值事件驱动仿真器维护全局动态时间轮追踪 0、1、X、Z 与皮秒级门延迟，适合高精度网表验证但指针跳转开销较大。Verilator 折叠为二值整数并在编译期对组合无环图做静态拓扑排序直译 C++，吞吐提速百倍达兆赫兹级。

## 跨语言协同调测与门级网表流片签核阶梯
<!-- 大纲 协同调测与网表签核 -->

![](fig/dpi_lint_gls.svg){width=64%}

借助 DPI-C 接口与 C++ 顶层封装，处理器仿真核可按退休指令同步对接参考模型差分测试并驱动虚拟外设窗口。流片签核须依次通过静态跨时钟域检查、零延时门级网表仿真与反标 SDF 寄生延迟的带时序后仿真。

## 静态跨时钟域检查与门级未知态传播

::: {.并排 left=55%}
```python
def eval_x_optimism_rtl_vs_gate(sel, a, b):
    """对比四值逻辑下 RTL 条件分支（X 态乐观走假分支）与二选一门级多路器网表的输出差异。"""
    rtl_if_out = a if sel == "1" else b
    gate_mux_out = logic4_or(logic4_and(sel, a), logic4_and(logic4_not(sel), b))
    consensus_mux_out = logic4_or(gate_mux_out, logic4_and(a, b))
    return rtl_if_out, gate_mux_out, consensus_mux_out
```

结构化静态检查无需激励即可毫秒级穷举拦截漏同步器、同步前组合毛刺与多比特二进制直连。当选择线 `sel` 未复位处于未知态 X 且两输入相异时，RTL 条件分支乐观走假分支掩盖故障，零延时门级多路器严格传播 X 暴露漏复位源头。
:::

## 芯片全周期五类验证与调测平台定位

| 验证与调测平台 | 建模精度 | 典型吞吐率 | 核心工程阶段 |
|---|---|---|---|
| 二值周期编译仿真（Verilator） | 二值周期精确 | 100 kHz 至 5 MHz | 微结构迭代、差分测试与虚拟板卡 |
| 四值事件驱动仿真（VCS / Xcelium） | 四值行为时序 | 1 kHz 至 100 kHz | 总线验证平台、硬核联调与覆盖率 |
| FPGA 硬件原型（第 3.6.3 节） | 真实硅片周期 | 10 MHz 至 100 MHz | 操作系统全栈实测与外部高速接口 |
| 零延时门级仿真（Zero-Delay GLS） | 四值标准单元 | 100 Hz 至 5 kHz | 破除未知态乐观盲区与电源域隔离 |
| 反标 SDF 后仿真（Timing GLS） | 四值加寄生延迟 | 1 Hz 至 100 Hz | 终审上电切频序列与时序例外约束 |

前端微结构日常迭代依托二值周期编译仿真与差分测试获取高吞吐与全信号可见性，流片签核终审依托零延时与反标延迟门级网表仿真兜底物理可靠性。
