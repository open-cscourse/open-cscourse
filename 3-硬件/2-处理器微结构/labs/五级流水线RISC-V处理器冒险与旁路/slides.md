# 五级流水线 RISC-V 处理器冒险与旁路实验

## 实验目标与五级流水线数据通路

<!-- 大纲 数据通路与同步时序模型 -->

![](fig/datapath.svg){width=58%}

本实验基于纯 Python 3 实现 RV32I 七指令（`ADD`、`SUB`、`ADDI`、`LW`、`SW`、`BEQ`、`JAL`）周期精确模拟器，沿四个里程碑消减数据停顿与分支冲刷，并验证全部配置与黄金单周期解释器逐比特等价。

## 同步双缓冲锁存与四阶段里程碑

::: {.并排 left=50%}
| 里程碑配置 | 旁路策略 | 分支预测 |
| --- | --- | --- |
| `1_stall_only` | 无旁路，全停顿 | 静态不跳 |
| `2_alu_forwarding` | ALU 双级旁路 | 静态不跳 |
| `3_load_use_interlock` | 全旁路 + 1 拍互锁 | 静态不跳 |
| `4_bht_2bit` | 全旁路 + 1 拍互锁 | BTB + 2 位 BHT |

每个时钟周期满足严格周期守恒律：

$$T_{\text{cycles}} = N_{\text{retired}} + N_{\text{stall}} + N_{\text{flush}} + 4$$

写回级前半周期写寄存器堆，译码级后半周期读寄存器堆；四组级间寄存器采用双缓冲在上升沿统一锁存。

```python
        # 5. Latch pipeline registers on rising clock edge
        self.mem_wb = next_mem_wb
        self.ex_mem = next_ex_mem
        self.id_ex = next_id_ex
        self.if_id = next_if_id
        self.pc = next_pc
        self.metrics.cycles += 1

        pipeline_empty = not (
            self.if_id.valid or self.id_ex.valid or self.ex_mem.valid or self.mem_wb.valid
        )
        return pipeline_empty and not (0 <= self.pc < self.end_pc)
```
:::

## RAW 数据冒险与双级旁路网络

<!-- 大纲 数据冒险、旁路与载入互锁 -->

![](fig/forwarding.svg){width=56%}

算术与链接指令在执行级末即产出结果，无需等待写回。旁路单元须严守三项规则：EX/MEM 优先级高于 MEM/WB、零号寄存器 `x0` 永不转发、`SW` 需同时对基址 `rs1` 与存储数据 `rs2` 执行旁路。

## 冒险检测与旁路转发核心实现

::: {.并排 left=50%}
```python
        if not self.config.enable_alu_forwarding:
            # Milestone 1: stall on any RAW dependency in EX or MEM.
            if ex_hit:
                return True, ex_inst.mem_read
            if mem_hit:
                return True, mem_inst.mem_read
            return False, False

        if not self.config.enable_load_forwarding:
            # Milestone 2: ALU results forward, LW still stalls until WB.
            if ex_hit and ex_inst.mem_read:
                return True, True
            if mem_hit and mem_inst.mem_read:
                return True, True
            return False, False

        # Milestones 3 & 4: full forwarding + 1-cycle load-use interlock.
        if ex_hit and ex_inst.mem_read:
            return True, True
        return False, False
```

```python
        # Priority 1: EX/MEM -> EX (most recent ALU result)
        if (
            self.ex_mem.valid
            and self.ex_mem.inst is not None
            and self.ex_mem.inst.reg_write
            and not self.ex_mem.inst.mem_read
            and self.ex_mem.inst.rd == reg_idx
        ):
            self.metrics.fwd_ex_to_ex += 1
            return self.ex_mem.alu_result

        # Priority 2: MEM/WB -> EX (ALU result, plus LW data when enabled)
        if (
            self.mem_wb.valid
            and self.mem_wb.inst is not None
            and self.mem_wb.inst.reg_write
            and self.mem_wb.inst.rd == reg_idx
        ):
            if not self.mem_wb.inst.mem_read or self.config.enable_load_forwarding:
                self.metrics.fwd_mem_to_ex += 1
                return self.mem_wb.write_val
```
:::

左栏按配置分级控制停顿粒度，右栏按先 EX/MEM 后 MEM/WB 顺序转发，并显式禁止从 EX/MEM 转发尚未读取内存的 `LW` 地址。

## 载入使用单周期互锁时序演化

![](fig/load_use.svg){width=58%}

`LW` 在访存级末才取得内存字，与紧邻消费者存在 1 拍因果缺口。硬件在 T4 冻结取指与译码并插入单气泡，T5 经 MEM/WB 旁路送达数据；距离 2 依赖则无需停顿直接转发。

## 控制冒险冲刷与两位饱和预测器

<!-- 大纲 动态分支预测与基准实测 -->

![](fig/branch_fsm.svg){width=58%}

分支在执行级判决，误预测须清空 ID/EX 与 IF/ID 共损失 2 拍。两位饱和计数器由强跳转态 11 遇偶发不跳仅退至弱跳转态 10，下轮热路径仍准确命中，避免连续双误判。

## 两位饱和预测器实现与测试入口

::: {.并排 left=55%}
```python
    def predict(self, pc: int) -> Tuple[bool, int]:
        entry = self.btb.get(pc)
        if entry is None:
            return False, pc + 4
        target, is_uncond = entry
        if is_uncond:
            return True, target
        taken = self.bht[self._idx(pc)] >= 2
        return (True, target) if taken else (False, pc + 4)

    def update(self, pc: int, target: int, actual_taken: bool, is_uncond: bool) -> None:
        if actual_taken or is_uncond:
            self.btb[pc] = (target, is_uncond)
        if not is_uncond:
            idx = self._idx(pc)
            if actual_taken:
                self.bht[idx] = min(3, self.bht[idx] + 1)
            else:
                self.bht[idx] = max(0, self.bht[idx] - 1)
```

```bash
cd code
python3 pipeline_sim.py
python3 test.py
```

自动化验证套件覆盖 7 项检查：

- 3 负载 × 4 配置逐比特等价验证
- 全部 12 组周期守恒律精确校验
- EX/MEM 优先级、`x0` 与 `SW` 旁路
- 载入互锁（2 拍降至 1 拍 / 0 拍）
- 两位预测滞回与 `JAL` 链接写回
- 定量 CPI 加速比与文档代码一致性
:::

## 四阶段里程碑 CPI 分解实测

![](fig/cpi_breakdown.svg){width=54%}

数组求和循环 CPI 从 1.995 逐级降至 1.201（总加速 1.66 倍），热分支过滤负载 CPI 从 1.790 降至 1.100（总加速 1.63 倍），每项收益均可严格归因到数据停顿或分支冲刷。

## 三类基准实测对比与微结构洞见

| 工作负载 | 基线 CPI (M1) | ALU 旁路 (M2) | 载入互锁 (M3) | 两位预测 (M4) | 总加速比 |
| --- | ---: | ---: | ---: | ---: | ---: |
| `array_sum` | 1.995（397 拍） | 1.673（333 拍） | 1.513（301 拍） | 1.201（239 拍） | 1.66 倍 |
| `load_use_chain` | 1.863（272 拍） | 1.863（272 拍） | 1.589（232 拍） | 1.329（194 拍） | 1.40 倍 |
| `branch_filter` | 1.790（358 拍） | 1.790（358 拍） | 1.630（326 拍） | 1.100（220 拍） | 1.63 倍 |

- 访存链瓶颈：`load_use_chain` 证明纯算术旁路对指针追踪无效，必须依赖载入互锁将停顿由 80 拍减半至 40 拍。
- 跨迭代旁路：`array_sum` 开启 BTB 消除回边冲刷后，MEM 旁路由 32 次激增至 63 次，展现软硬件交互效应。
- 滞回与调度：`branch_filter` 借指令调度实现 0 停顿，两位计数器抵御 4 次孤立冷异常将误预测从 61 次压至 8 次。

## 拓展挑战与实验评分细则

| 评分维度 | 分值 | 核心验收门槛 |
| --- | ---: | --- |
| 流水线基线与架构等价性 | 25 | 四组寄存器双缓冲无误，12 组运行与单周期参考逐比特一致 |
| 双级旁路转发与边界处理 | 25 | 通过 EX/MEM 优先、`x0` 硬连线保护与 `SW` 数据端旁路测试 |
| 载入使用单周期互锁 | 20 | 距离 1 停顿 1 拍、距离 2 零停顿，`load_use_chain` 停顿 80 降至 40 |
| 两位饱和分支预测与 BTB | 20 | 正确实现四态饱和更新与 2 拍冲刷，`branch_filter` 误预测 61 降至 8 |
| 实验报告与定量归因分析 | 10 | 完整验证周期守恒律并阐释跨迭代旁路与滞回保护机制 |

拓展挑战：（1）对 `array_sum` 实施循环展开与指令调度消除最后 32 拍停顿；（2）实现译码级分支早判并权衡新增停顿；（3）对比 1 位与 2 位预测器及窄 BHT 别名冲突。
