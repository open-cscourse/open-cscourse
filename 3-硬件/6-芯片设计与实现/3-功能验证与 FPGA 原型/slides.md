# 功能验证与 FPGA 原型

## 本节逻辑脉络与核心工程追问

<!-- 大纲 覆盖率与测试平台 -->

![](fig/roadmap.svg){width=74%}

千万美元流片不可逆性要求前端锁定功能零缺陷。本节依次剖析双覆盖测试平台、差分与形式化验证、FPGA 架构及原型加速权衡。

## 分层自动化测试平台与双维覆盖率闭环

![](fig/uvm_coverage_loop.svg){width=68%}

激励、驱动、监视与计分板将业务事务同引脚时序解耦；代码覆盖率与功能交叉覆盖率双双达标且零失配，方可签署功能冻结。

## 受约束随机事务计分板与交叉覆盖收敛

::: {.并排 left=50%}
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
    hit_bins = set()
    mismatches = 0
```

```python
            # DUT 同步读写语义（空态禁读、满态仅在并发读出腾位时允许同拍写入）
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
            if req_push and len(ref_q) < depth:
                ref_q.append(wdata)
```
:::

轻载无偏随机跑 `400` 拍停于 `66.7%` 交叉覆盖率，经三段权重反馈调整后仅 `240` 拍即收敛至 `100%` 满覆盖。

## 协同差分测试与形式化模型检验

<!-- 大纲 差分测试与形式化 -->

![](fig/difftest_and_formal.svg){width=68%}

提交级锁步比对配合异步中断注入实现十亿拍指令流实时裁决；有界模型检验免激励搜寻深层反例，等价性检查守卫综合网表。

## 提交级锁步裁决与有界模型检验反例搜索

::: {.并排 left=49%}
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
                    "cex_trace": nxt_trace,
```
:::

常规轻载随机跑 `3000` 拍漏检环形队列边界回绕漏洞，有界模型检验仅检索 `161` 次状态转移即导出 `8` 拍最短反例波形。

## 异构岛式 FPGA 架构与比特流映射流程

<!-- 大纲 FPGA 架构与工具链 -->

![](fig/fpga_arch_and_flow.svg){width=68%}

配置 SRAM 赋予查找表与开关盒无限次现场硬件重构灵活性；可编程互连占全片逾七成面积，经五步编译生成配置比特流。

## 查找表配置 SRAM 真值编码与硬件多路求值

::: {.并排 left=52%}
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

`4-LUT` 用 `16` 个配置 SRAM 位表达全部 `65536` 种四变量函数；六变量组合锥切分为两级 `4-LUT` 后经 `64` 向量等价核验零误差。

## 四级平台速度光谱与 FPGA/ASIC 物理经济边界

<!-- 大纲 原型移植与加速权衡 -->

![](fig/prototyping_and_tradeoff.svg){width=68%}

`50 MHz` 原型较软件仿真提速万倍，移植须改门控时钟为 `CE` 并映射多口存储；小批量低延迟迭代选 FPGA，大规模定型量产选 ASIC。

## 系统验证耗时比与千万美元掩膜盈亏平衡核算

```python
def evaluate_fpga_asic_tradeoff(workload_cycles, sw_sim_khz, emulator_mhz,
                                fpga_proto_mhz, asic_ghz,
                                nre_asic_usd, unit_asic_usd, unit_fpga_usd):
    """对比四级验证/执行平台的负载运行耗时，并核算定制 ASIC 相对 FPGA 的量产盈亏平衡点。"""
    t_sw_s = workload_cycles / (sw_sim_khz * 1e3)
    t_emu_s = workload_cycles / (emulator_mhz * 1e6)
    t_fpga_s = workload_cycles / (fpga_proto_mhz * 1e6)
    t_asic_s = workload_cycles / (asic_ghz * 1e9)
    crossover_units = math.ceil(nre_asic_usd / (unit_fpga_usd - unit_asic_usd))
    return {
        "sw_sim_hours": round(t_sw_s / 3600.0, 2), "sw_sim_days": round(t_sw_s / 86400.0, 2),
        "emulator_s": round(t_emu_s, 1), "fpga_proto_s": round(t_fpga_s, 1),
        "asic_s": round(t_asic_s, 2), "proto_speedup_vs_sw": round(t_sw_s / t_fpga_s, 1),
        "crossover_units": crossover_units,
    }
```

启动 Linux 在 `5 kHz` 仿真需 `4.63 天`，`50 MHz` 原型缩至 `40 秒`；`1200` 万美元掩膜成本在 `30,000` 颗出货量处跨过盈亏平衡点。
