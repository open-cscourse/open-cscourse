# DRAM 与内存控制器

## 1T1C 破坏性读出与行缓冲再生闭环
<!-- 大纲 单元物理与多级阵列 -->

![](fig/cell_read_restore.svg){width=64%}

字线导通后 25 fF 单元电容与高寄生电容位线电荷共享，仅产生约 55 mV 微弱压差且原态当场破坏。交叉耦合差分灵敏放大器经正反馈将位线拉至满幅锁存为 2 KiB 至 8 KiB 行缓冲，并反向给电容满幅回充。

## 通道至子阵列六级并行与物理地址映射

![](fig/dram_hierarchy_mapping.svg){width=64%}

DRAM 按独立通道、锁步内存列、体组、存储体与子阵列层层切分，在截短局部位线的同时提供多体并发通路。缓存行交错映射叠加异或存储体散列可打散二次幂步长冲突，兼收存储体级并行与行缓冲命中之利。

## 地址位域交错映射与多体并发度对比

::: {.并排 left=55%}
```python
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

把存储体索引紧贴在最低 6 位缓存行偏移之上，令连续 16 个 64 B 请求均匀散列激活全部 16 个存储体重叠延迟。当第 17 个缓存行（偏移 1024 B）回绕第 0 号存储体时，依旧命中已打开的第 0 行缓冲。
:::

## 存储体同步状态机与三级延迟阶梯
<!-- 大纲 命令时序与状态机 -->

![](fig/cmd_timing_timeline.svg){width=64%}

行命中直接拍发 `RD`，仅需约 14 ns 列选通延迟即可输出首笔突发数据。行关闭需依次经历 `ACT` 与 `RD` 约 28 ns，而行冲突须等满 $t_{\text{RAS}}$ 后串行执行 `PRE`、`ACT` 与 `RD`，耗时逾 42 ns。

## 核心时序参数与页管理策略取舍

| 时序符号 | 物理含义与电路约束根源 | 典型量级 |
|---|---|---|
| $t_{\text{RCD}}$ | 发 `ACT` 开启字线至行缓冲建立稳定电平、允许发 `RD`/`WR` 的间隔 | 13.5 至 16 ns |
| $t_{\text{CL}}$ | 发 `RD` 选通列多路器至首拍数据抵达颗粒外部引脚的延迟 | 13.5 至 16 ns |
| $t_{\text{RAS}}$ / $t_{\text{RP}}$ | 行最小激活回充窗口（32 至 35 ns）与预充电均衡时间（13.5 至 16 ns） | $t_{\text{RC}} \approx 48\ \text{ns}$ |
| $t_{\text{CCD\_S}}$ / $t_{\text{CCD\_L}}$ | 跨体组短列间隔（4 拍满载总线）与同体组长列间隔（6 至 8 拍） | 4 至 8 拍时钟 |

高空间局部性负载采用开放页策略保留打开行以博取 14 ns 命中捷径。强随机访存负载采用带自动预充电的关闭页命令 `RDA` 与 `WRA`，将高概率异行冲突提前降级为 28 ns 的行关闭访问。

## 周期精确的存储体命令时序状态机

::: {.并排 left=55%}
```python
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

周期 0 激活第 5 行于周期 28 返回数据，周期 20 复读第 5 行触发行命中仅耗 14 周期。周期 25 改读第 8 行遭遇冲突，因距周期 0 尚不满 32 周期回充下限，`PRE` 推迟至周期 32 发出，至周期 74 才返回数据。
:::

## 分离队列写排空与 FR-FCFS 乱序重排
<!-- 大纲 控制器调度与多核 QoS -->

![](fig/controller_frfcfs.svg){width=64%}

控制器分离读写队列，依托写队列旁路转发与 80% 至 30% 高低水位线成批写排空，大幅摊薄双向数据总线转向静默开销。FR-FCFS 优先提拔命中当前打开行的请求，把 6 笔交替异行访问的总周期从 258 压缩至 82。

## 多核共享存储体饥饿与三层 QoS 治理

![](fig/multicore_qos.svg){width=64%}

多核共享存储体时，流式高局部性线程源源不断的同页命中会持续插队，饿死随机访存核心的关键读缺失。现代系统通过 PAR-BS 时间批协同、TCM 敏感与吞吐分簇洗牌以及硬件带宽限流兑现多租户服务质量。

## 行命中优先与公平插队封顶调度模拟

::: {.并排 left=55%}
```python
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

流式线程打开第 0 行后连发 20 笔命中请求时，纯 `"fr_fcfs"` 迫使周期 1 到达的敏感线程苦等 139.0 周期。启用 `streak_cap=3` 的 `"fair_cap"` 限制最多连续插队 3 次后让出存储体，将敏感线程等待压降至 73.0 周期。
:::

## 温度依赖漏电、分级刷新与子阵列并行
<!-- 大纲 刷新保持与代际演进 -->

![](fig/refresh_salp_rowhammer.svg){width=64%}

结温跨过 85 °C 使刷新间隔从 7.8 μs 减半至 3.9 μs，RAIDR 用紧凑布隆过滤器仅对极少数弱行保原频刷新即可消除逾七成刷新命令。子阵列级并行解耦同体内部子阵列的 `PRE` 与 `ACT`，隐藏同体冲突停顿。

## 分级保持刷新吞吐率损耗定量核算

::: {.并排 left=55%}
```python
    if trefi_ns <= 0 or trfc_ns < 0 or slow_mult < 1:
        raise ValueError("invalid refresh timing parameters")
    uniform_loss = trfc_ns / trefi_ns
    freq_scale = weak_row_ratio + (1.0 - weak_row_ratio) / slow_mult
    tiered_loss = uniform_loss * freq_scale
    saved_ratio = 1.0 - freq_scale
    return round(uniform_loss, 4), round(tiered_loss, 4), round(saved_ratio, 4)
```

32 Gb 颗粒（$t_{\text{RFC}} = 410\ \text{ns}$）在超 85 °C 高温下全行统一刷新吞吐损耗翻倍至 10.51%。按 1% 弱行保 64 ms 刷新、99% 强行放宽 4 倍周期后，直接节降 74.25% 刷新命令并将高温损耗压回 2.71%。
:::

## 代际标准带宽能效谱系与多级低功耗控能

![](fig/ddr_lpddr_hbm_spectrum.svg){width=64%}

DDR5 双 32 位子通道主攻大容量服务器，LPDDR5X 短走线低摆幅服务移动终端，HBM3 凭硅穿孔叠封与 1024 位硅中介层兑现单栈逾 819 GB/s 带宽及三分之一比特能耗。配合掉电态、自刷新态与内存动态调压调频，主存得以按负载成比例耗能。
