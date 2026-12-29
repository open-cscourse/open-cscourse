# 总线与系统互连

## 并行总线偏斜困局转向高速串行链路
<!-- 大纲 总线偏斜与片上流水 -->

![](fig/parallel_skew_serdes.svg){width=64%}

宽并行共享总线受多负载寄生电容与多线走线偏斜制约，全局同步采样频率被困在百兆赫兹区间。现代芯片间互连改用低压差分串行点对点通道，借逐通道嵌入式时钟恢复将单路速率推升至 32 至 64 GT/s。

## 多主赤字轮询与分离事务总线流水

::: {.并排 left=55%}
```python
def compare_atomic_vs_split_bus(num_txns, addr_cycles=1, mem_latency=20, data_beats=4):
    """对比原子锁总线与地址数据解耦分离事务总线的总耗时周期、数据总线利用率及吞吐加速比。"""
    atomic_cycles = num_txns * (addr_cycles + mem_latency + data_beats)
    req_done, resp_free = 0, 0
    for _ in range(num_txns):
        req_done += addr_cycles
        resp_free = max(resp_free, req_done + mem_latency) + data_beats
    total_data = num_txns * data_beats
    return {
        "atomic_cycles": atomic_cycles, "split_cycles": resp_free,
        "atomic_util": round(total_data / atomic_cycles, 4),
        "split_util": round(total_data / resp_free, 4),
        "speedup": round(atomic_cycles / resp_free, 2),
    }
```

赤字轮询按每轮配额跨轮累加余额，兼顾防饥饿公平性与变长突发的带宽权重分配。分离事务总线将地址请求与数据响应解耦，在 20 拍访存延迟下使 8 笔读事务提速 3.77 倍，64 笔深流水数据利用率达 92.42%。
:::

## 双槽防滑寄存器切片切断双向组合长线

::: {.并排 left=55%}
```python
    def step(self, s_valid, s_data, m_ready):
        """在时钟上升沿采样两端握手信号，推进主寄存器与防滑暂存槽状态并返回本拍输出。"""
        s_ready, m_valid, m_data = self.outputs()
        in_fire, out_fire = bool(s_valid) and s_ready, m_valid and bool(m_ready)
        if out_fire or not self.pipe_valid:
            if self.skid_valid:
                self.pipe_valid, self.pipe_data = True, self.skid_data
                self.skid_valid, self.skid_data = False, None
            else:
                self.pipe_valid, self.pipe_data = (True, s_data) if in_fire else (False, None)
        elif in_fire:
            self.skid_valid, self.skid_data = True, s_data
        return s_ready, m_valid, m_data
```

源端 `VALID` 严禁在组合逻辑上依赖宿端 `READY`，且拉高后必须携有效载荷稳定保持至同高成拍。双槽切片由 `pipe_reg` 直驱下游 `m_valid`、由防滑槽空闲位直驱上游 `s_ready`，实现零气泡直通与无损反压。
:::

## 片上 AXI4 五通道分离与乱序突发传输
<!-- 大纲 片上 AXI 与多体交叉网 -->

![](fig/axi_channels_ooo.svg){width=64%}

AXI4 将片上接口拆分为 `AR`、`R`、`AW`、`W` 与 `B` 五条独立全双工握手通道，支持单次发地址的多拍突发传输。各通道凭事务标识 `AxID` 实施同号严格保序、异号自由超车回传，消除慢速主存行冲突引发的队头阻塞。

## AXI4 异标识快命中超车与分层服务质量

::: {.并排 left=55%}
```python
def simulate_axi_ooo_reads(requests, data_beats=2):
    """模拟 AXI4 读通道同 ARID 严格保序、异 ARID 乱序交织完成以消除慢速访问队头阻塞的时序。"""
    last_id_ready, candidates = {}, []
    for seq, (issue_cyc, arid, tag, mem_lat) in enumerate(requests):
        ordered_ready = max(issue_cyc + mem_lat, last_id_ready.get(arid, 0))
        last_id_ready[arid] = ordered_ready
        candidates.append((ordered_ready, seq, arid, tag))
    r_bus_free, completions = 0, []
    for ready_cyc, _, arid, tag in sorted(candidates):
        r_bus_free = max(r_bus_free, ready_cyc) + data_beats
        completions.append((tag, arid, r_bus_free))
    return completions
```

异 `ARID` 的快命中请求可越过在途慢缺失先行占用 `R` 通道回传，同 `ARID` 请求则严格保序以维护单线程内存因果序。现代 SoC 进一步借降频桥隔离低功耗 APB 慢外设，并用入口令牌桶配合 `AxQOS` 优先级守护实时截止期。
:::

## 多体交叉存储体冲突与异或地址哈希

::: {.并排 left=55%}
```python
def eval_crossbar_bank_conflict(addr_batches, num_banks=8, line_shift=6, xor_hash=False):
    """核算交叉开关访问多体交叉存储的每拍并发授予数与体冲突率，对比取模交错与异或哈希映射。"""
    total_reqs, granted_reqs = 0, 0
    for addrs in addr_batches:
        hit_banks = set()
        for addr in addrs:
            line_idx = addr >> line_shift
            bank = ((line_idx ^ (line_idx >> 3)) % num_banks) if xor_hash else (line_idx % num_banks)
            hit_banks.add(bank)
        total_reqs += len(addrs)
        granted_reqs += len(hit_banks)
    conflict_rate = (total_reqs - granted_reqs) / total_reqs if total_reqs else 0.0
    avg_concurrency = granted_reqs / len(addr_batches) if addr_batches else 0.0
    return round(avg_concurrency, 3), round(conflict_rate, 4)
```

全连接交叉开关支持异体无阻塞并发，但 512 B 跨步列访问在 8 体低位取模下会引发 75% 的严重同体碰撞。将低位行号与高位行索引按位异或生成体号，即可在不破坏顺序访问零冲突的前提下恢复 4 路满并发吞吐。
:::

## PCIe 点对点树形拓扑与三层包协议栈
<!-- 大纲 PCIe、CXL 与多卡互连 -->

![](fig/pcie_tree_stack.svg){width=64%}

PCIe 由处理器根复合体经交换开关扇出连接各端点，每段链路均为独占阻抗匹配的全双工串行管道。协议栈自顶向下由事务层 TLP 封装、数据链路层序号加 `LCRC` 校验与物理层 128b/130b 或 PAM4 条带化三级流水构成。

## PCIe 事务层切分读与三池信用流控

![](fig/pcie_split_credit.svg){width=64%}

内存写采用发后即忘的单向投递事务，内存读则拆分为携带唯一标签的 `MemRd` 请求与异步回传的 `CplD` 完成包。接收端设立投递、非投递与完成三套物理隔离信用池向源端预通告空槽，从根源上杜绝缓冲溢出与写堵读死锁。

## PCIe 最大载荷净荷效率与信用窗口上限

![](fig/pcie_mps_efficiency.svg){width=64%}

在每包固定 22 B 封装开销的 PCIe 5.0 x16 链路上，单包载荷从 8 B 增至 256 B 可令有效净荷带宽从 16.80 GB/s 跃升至 58.03 GB/s。非投递 DMA 读还受完成信用池除以往返延迟的带宽延迟积约束，250 ns 延迟下须配置至少 16 KiB 信用缓冲。

## CXL 复用物理层统一缓存一致性内存域

![](fig/cxl_three_protocols.svg){width=64%}

CXL 直接复用 PCIe 5.0 与 6.0 高速串行引脚，动态时分复合 `CXL.io`、`CXL.cache` 与 `CXL.mem` 三路子协议。加速器可按 64 B 缓存行一致性窥探主机内存，主机亦可凭常规 `load` 与 `store` 指令百纳秒级直访设备扩展内存池。

## NVLink 与 NVSwitch 多卡无阻塞全互连

![](fig/nvlink_nvswitch_fabric.svg){width=64%}

传统 PCIe 树根不足 64 GB/s 的汇聚带宽难以支撑多 GPU 大模型张量并行与全规约集合通信。多颗 GPU 经多芯片 NVSwitch 组成全交叉无阻塞直连织物，提供单卡双向 900 GB/s 至 1.8 TB/s 显存语义直访与硬件网内规约吞吐。
