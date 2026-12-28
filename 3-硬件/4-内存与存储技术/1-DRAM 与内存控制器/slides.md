# DRAM 与内存控制器

## 本节逻辑脉络与核心问题

<!-- 大纲 存储单元与多级并行结构 -->

![](fig/roadmap.svg){width=74%}

极简漏电单电容阵列依托多级并行与片上控制器支撑大容量主存。本节依次探讨 1T1C 阵列、命令时序与标准、乱序调度抗干扰及刷新控能。

## 1T1C 破坏性读出闭环与六级并行结构

![](fig/cell_hierarchy.svg){width=73%}

字线导通触发电容与高电容位线电荷共享，差分灵敏放大器再生放大压差并兼作行缓冲满幅回写；通道至子阵列六级组织释放多路并发吞吐。

## 物理地址位域切分与存储体交错映射

```python
def map_dram_address(byte_addr, policy="cacheline_interleave", num_banks=16, row_bytes=8192, line_bytes=64):
    """将字节物理地址按指定映射策略拆解为 (row, bank, col) 三元组。"""
    line_idx = byte_addr // line_bytes
    cols_per_row = row_bytes // line_bytes
    if policy == "row_locality":
        col = line_idx % cols_per_row
        bank = (line_idx // cols_per_row) % num_banks
    elif policy == "cacheline_interleave":
        bank = line_idx % num_banks
        col = (line_idx // num_banks) % cols_per_row
    else:
        raise ValueError(f"unknown policy: {policy}")
    row = line_idx // (cols_per_row * num_banks)
    return row, bank, col
```

将存储体索引置于紧邻 `64 B` 缓存行偏移之上，可令连续 `16` 个缓存行均匀散列激活全部存储体流水，并在回绕同体时继续命中行缓冲。

## 存储体三类访存时序与主流代际标准

<!-- 大纲 命令状态机与代际标准 -->

![](fig/cmd_timing_standards.svg){width=73%}

行命中仅需 `tCL`，行关闭需 `tRCD` 加 `tCL`，行冲突还须满 `tRAS` 并等待 `tRP`；DDR5 双子通道、LPDDR5X 低摆幅与 HBM3 超宽堆栈各有所专。

## 周期精确的存储体命令与时序状态机

::: {.并排 left=46%}
```python
    def precharge(self, now):
        """若当前有激活行，满足 tRAS 与列突发完成后发出 PRE 关闭行缓冲。"""
        if self.open_row is not None:
            t_pre = max(now, self.act_cycle + self.t_ras, self.col_free_cycle)
            self.pre_done_cycle = t_pre + self.t_rp
            self.open_row = None
        return self.pre_done_cycle
```

```python
    def access(self, arrival_cycle, target_row):
        """服务单笔读请求，返回 (状态分类, 首笔数据就绪周期)。"""
        if self.open_row == target_row:
            t_rd = max(arrival_cycle, self.act_cycle + self.t_rcd, self.col_free_cycle)
            self.col_free_cycle = t_rd + self.t_burst
            return "HIT", t_rd + self.t_cl
        if self.open_row is None:
            t_act = max(arrival_cycle, self.pre_done_cycle)
            outcome = "CLOSED"
        else:
            t_act = self.precharge(arrival_cycle)
            outcome = "CONFLICT"
        self.open_row, self.act_cycle = target_row, t_act
        t_rd = t_act + self.t_rcd
        self.col_free_cycle = t_rd + self.t_burst
        return outcome, t_rd + self.t_cl
```
:::

状态机严格守护 `tRAS` 电荷回充下限与 `tRP`、`tRCD`、`tCL` 间隔，行冲突延迟超过行命中的三倍。

## 内存控制器架构、乱序调度与多核干扰

<!-- 大纲 内存控制器与服务质量 -->

![](fig/controller_qos.svg){width=73%}

分离读写队列配高低水位线写排空摊薄总线转向开销；FR-FCFS 提拔行命中提升吞吐，在多核混部下需配合批调度与线程分簇防止跨核饥饿。

## 行命中优先重排序与连续插队上限控制

::: {.并排 left=48%}
```python
def pick_next_request(ready_q, open_row, hit_streak, policy="fr_fcfs", streak_cap=4):
    """在已到达就绪队列中按 FCFS、FR-FCFS 或带插队上限的公平策略选出下一笔请求下标。"""
    if policy == "fcfs" or open_row is None:
        return 0, 0
    if policy == "fair_cap" and hit_streak >= streak_cap and ready_q[0][2] != open_row:
        return 0, 0
    for idx, (_, _, req_row) in enumerate(ready_q):
        if req_row == open_row:
            new_streak = hit_streak + (1 if idx > 0 else 0)
            return idx, new_streak
    return 0, 0
```

```python
def simulate_scheduler(requests, policy="fr_fcfs", streak_cap=4):
    """在共享存储体上模拟多线程请求调度，返回各线程平均访存延迟字典与总完成周期。"""
    pending = sorted(requests, key=lambda r: r[0])
    ready_q, bank, now, hit_streak = [], DramBank(), 0, 0
    latencies = {}
    while pending or ready_q:
        if not ready_q and pending and now < pending[0][0]:
            now = pending[0][0]
        while pending and pending[0][0] <= now:
            ready_q.append(pending.pop(0))
        idx, hit_streak = pick_next_request(ready_q, bank.open_row, hit_streak, policy, streak_cap)
        arr, tid, row = ready_q.pop(idx)
        _, done_cycle = bank.access(now, row)
        now = bank.col_free_cycle
        while pending and pending[0][0] <= now:
            ready_q.append(pending.pop(0))
        latencies.setdefault(tid, []).append(done_cycle - arr)
    avg_lat = {tid: round(sum(v) / len(v), 2) for tid, v in latencies.items()}
    return avg_lat, done_cycle
```
:::

交替行测试中 FR-FCFS 将完成时间从 `258` 缩至 `82` 周期；多核干扰下设置 `streak_cap=3` 将敏感线程等待从 `139.0` 压至 `73.0` 周期。

## 温度漏电分级刷新、子阵列并行与控能

<!-- 大纲 刷新保持、缩放与控能 -->

![](fig/refresh_salp_power.svg){width=73%}

高温漏电倍增与大容量拉长 `tRFC`，布隆过滤器分级刷新消除逾七成刷新；子阵列级并行重叠预充电与激活，多级掉电自刷新压降待机能耗。

## 高温刷新吞吐损耗与布隆过滤器分级刷新

```python
def calc_refresh_overhead(trefi_ns, trfc_ns, weak_row_ratio=0.01, slow_mult=4):
    """核算全行统一刷新与基于布隆过滤器的分级保持刷新（RAIDR）吞吐率损耗及节降比例。"""
    if trefi_ns <= 0 or trfc_ns < 0 or slow_mult < 1:
        raise ValueError("invalid refresh timing parameters")
    uniform_loss = trfc_ns / trefi_ns
    freq_scale = weak_row_ratio + (1.0 - weak_row_ratio) / slow_mult
    tiered_loss = uniform_loss * freq_scale
    saved_ratio = 1.0 - freq_scale
    return round(uniform_loss, 4), round(tiered_loss, 4), round(saved_ratio, 4)
```

对 `tRFC = 410 ns` 的 `32 Gb` 颗粒，超 `85 °C` 统一刷新损耗翻倍至 `10.51%`；按 `1%` 弱行原频与 `99%` 强行四倍降频可节降 `74.25%` 刷新并压回 `2.71%`。
