# 功能验证与 FPGA 原型

## 芯片验证的速度与可见性谱系
<!-- 大纲 受约束随机与覆盖率闭环 -->

![](fig/verif_spectrum.svg){width=64%}

前端验证耗费超七成研发人力，一处硅后死锁即可报废千万美元掩膜。从 5 kHz 仿真到 50 MHz 原型跨万倍速度差，须协同四道防线把关。

## 受约束随机分层自动化测试台

![](fig/uvm_testbench.svg){width=64%}

分层测试台将高层业务事务同周期引脚电平解耦以复用测试序列。激励器在约束域内产出事务，记分板联动黄金模型自动判错并反馈盲区。

## 同步队列随机激励与黄金记分板实现

::: {.并排 left=55%}
```python
def run_fifo_crv_session(depth, phase_weights, seed=42):
    """运行同步 FIFO 受约束随机测试平台，联动参考计分板并统计 3x4 功能交叉覆盖率。"""
    rng = random.Random(seed)
    dut_buf = [0] * depth
    wr_ptr, rd_ptr, count = 0, 0, 0
    ref_q = deque()
    all_bins = {
        (st, push, pop)
        for st in ("empty", "partial", "full")
        for push in (False, True)
        for pop in (False, True)
    }
```

```python
            do_pop = req_pop and (count > 0)
            do_push = req_push and (count < depth or do_pop)
            dut_rdata = dut_buf[rd_ptr] if do_pop else None
            if do_pop:
                rd_ptr = (rd_ptr + 1) % depth
            if do_push:
                dut_buf[wr_ptr] = wdata
                wr_ptr = (wr_ptr + 1) % depth
            count += (1 if do_push else 0) - (1 if do_pop else 0)

            # 事务级计分板（Scoreboard）黄金队列比对
            ref_rdata = ref_q.popleft() if req_pop and len(ref_q) > 0 else None
```
:::

函数 `run_fifo_crv_session` 对三种水位与四类请求求笛卡尔积构建 12 个交叉仓。黄金双端队列镜像满态同拍弹出腾位契约，实现随机流量零误报裁决。

## 双维覆盖率收敛曲线与交叉状态补洞

![](fig/coverage_closure.svg){width=64%}

代码覆盖率仅统计已写源码执行比例，须配合功能交叉覆盖率共同签核。轻载随机 400 拍停于 66.7% 漏检满态，三段加权反馈 240 拍即达 100%。

## 指令集协同差分测试与退休级锁步
<!-- 大纲 差分测试与形式化证明 -->

![](fig/commit_difftest.svg){width=64%}

乱序流水线含多拍停顿气泡，仅在指令退休瞬间同黄金模拟器建立等价契约。以 RTL 为主控经 DPI-C 同步注入外设与中断，可在算错当拍停机定位。

## 退休级锁步比对与异步事件同步代码

::: {.并排 left=55%}
```python
def run_commit_difftest(program_map, rtl_cycle_trace, sync_async_events=True):
    """在指令退休提交点锁步比对 RTL 流水线轨迹与黄金参考模型，定位首个架构状态偏差。"""
    iss = GoldenISS()
    committed = 0
    for cyc, evt in enumerate(rtl_cycle_trace):
        if not evt["valid_commit"]:
            continue  # 流水线停顿气泡或分支冲刷拍不触发架构级锁步比对
        if evt.get("irq_taken", False) and sync_async_events:
            iss.inject_irq()
        inst = program_map[iss.pc]
        mmio_data = evt.get("mmio_data") if sync_async_events else None
        ref_pc, ref_rd, ref_wdata = iss.step(inst, mmio_val=mmio_data)
```

```python
        committed += 1
        if (evt["pc"], evt["rd"], evt["wdata"]) != (ref_pc, ref_rd, ref_wdata):
            return {
                "pass": False,
                "fail_cycle": cyc,
                "committed": committed,
                "rtl_state": (evt["pc"], evt["rd"], evt["wdata"]),
                "ref_state": (ref_pc, ref_rd, ref_wdata),
            }
    return {"pass": True, "fail_cycle": None, "committed": committed}
```
:::

裁决器跳过气泡拍，退休拍同步注入中断与外设读值 42 后驱动模拟器单步比对。第 5 拍旁路故障误写 15 时，裁决器当场捕获其偏离真值 57 并锁定地址。

## 并发时序断言与有界模型检验反例搜索

![](fig/sva_bmc_formal.svg){width=64%}

有界模型检验免人工激励，按拍展开状态转移并连同求反断言交由求解器检索。可满足时直接导出最短反例波形，不可满足则证明界限内零违例。

## 有界模型检验最短反例搜索实现

::: {.并排 left=55%}
```python
def bmc_check_invariant(init_state, input_alphabet, step_fn, invariant_fn, max_bound):
    """有界模型检验（BMC），按拍数展开状态转移关系并搜寻违反 SVA 断言的最短反例输入波形。"""
    if not invariant_fn(init_state):
        return {"proven_up_to": 0, "cex_cycle": 0, "cex_trace": [], "explored": 1}

    visited = {init_state}
    frontier = deque([(init_state, [])])
    explored = 1
```

```python
    while frontier:
        cur_state, trace = frontier.popleft()
        if len(trace) >= max_bound:
            continue
        for inp in input_alphabet:
            nxt_state = step_fn(cur_state, inp)
            explored += 1
            nxt_trace = trace + [inp]
            if not invariant_fn(nxt_state):
                return {
                    "proven_up_to": None,
                    "cex_cycle": len(nxt_trace),
```
:::

针对环形队列满态指针回绕清零缺陷，常规轻载随机跑 3000 拍仍擦肩漏检。函数 `bmc_check_invariant` 仅检索 161 次转移即锁定 8 拍最短反例波形。

## 岛式 FPGA 查找表架构与跨片分割原型
<!-- 大纲 FPGA 架构与原型经济边界 -->

![](fig/fpga_lut_partition.svg){width=64%}

配置存储赋予查找表与开关盒重构灵活性，互连占全片逾七成面积与六成延迟。大型芯片原型须将门控时钟改接使能端、多体映射多口堆并跨片时分复用。

## 查找表配置掩码编码与硬件多路求值

::: {.并排 left=55%}
```python
def build_klut_sram(k, bool_fn):
    """将任意 K 变量布尔函数编码为 FPGA K-LUT 的 2^K 位配置 SRAM 真值表掩码。"""
    sram_mask = 0
    for addr in range(1 << k):
        inputs = tuple((addr >> bit) & 1 for bit in range(k))
        if bool_fn(*inputs):
            sram_mask |= 1 << addr
    return sram_mask
```

```python
def eval_klut(sram_mask, inputs):
    """模拟 K-LUT 内部 2^K 选 1 多路选择器树按输入引脚地址检索配置 SRAM 位。"""
    addr = 0
    for bit, val in enumerate(inputs):
        addr |= (val & 1) << bit
    return (sram_mask >> addr) & 1
```
:::

四输入查找表以 16 位配置存储覆盖全部 65536 种四变量函数并经多路树查表。六变量组合逻辑锥切分为两级查找表后，遍历 64 组向量核验零误差恒等。

## 同工艺物理代价与千万美元掩膜盈亏点

![](fig/fpga_asic_crossover.svg){width=64%}

同工艺纯软逻辑 FPGA 较定制硅片面积大 20 至 35 倍、动态功耗高逾十倍。在 1200 万美元掩膜成本与 400 美元单颗差价下，30,000 颗为量产盈亏交点。
