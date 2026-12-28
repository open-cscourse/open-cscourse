# 总线与系统互连

## 本节逻辑脉络与核心问题

<!-- 大纲 总线仲裁与分离事务 -->

![](fig/roadmap.svg){width=73%}

多主核心与高速外设受制于导线偏斜、存储延迟与端口争用。本节依次探讨总线仲裁与分离事务、AXI4 握手、交叉开关与片上 QoS 及 PCIe 互连。

## 共享总线多主仲裁与分离事务流水

![](fig/bus_arb_split.svg){width=69%}

赤字轮询按拍数配额兼顾无饥饿与带宽权重；分离事务将地址请求与数据响应解耦，隐藏数十拍主存寻址延迟实现连续流水压入。

## 原子锁总线与分离事务总线吞吐核算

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

主存延迟 `20` 拍下原子锁总线利用率仅 `16.0%`，分离事务 `8` 笔提速 `3.77` 倍，`64` 笔深流水利用率达 `92.42%`。

## 双向握手防死锁铁律与 AXI4 五通道

<!-- 大纲 双向握手与 AXI4 架构 -->

![](fig/axi_handshake_channels.svg){width=69%}

`VALID` 严禁组合依赖 `READY` 且拉高后须保持稳定至成拍；双槽切片切断双向长线，AXI4 以五通道与 `AxID` 实现全双工乱序并发。

## 双槽寄存器切片切断双向组合长线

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

畅通时数据经 `pipe_reg` 每拍零气泡直通；下游骤拉低 `m_ready` 当拍将在途拍滑入 `skid_reg` 并拉低次拍 `s_ready` 无损反压。

## AXI4 事务标识保序与异标识乱序完成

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

相同 `ARID` 请求严格按序完成以保障单流内存序，不同 `ARID` 快命中请求可超车越过慢速 DRAM 行冲突消除队头阻塞。

## 交叉开关、多体存储与分层总线服务质量

<!-- 大纲 交叉开关与片上服务质量 -->

![](fig/crossbar_soc_qos.svg){width=69%}

交叉开关实现异体无阻塞并发但具平方级面积代价；分层矩阵经降频桥隔离 APB 慢外设，借令牌桶与 `AxQOS` 守护硬实时截止期。

## 多体交叉存储体冲突与异或地址哈希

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

`512 B` 跨步列访问在 `8` 体低位取模下产生 `75%` 体冲突，引入高低位异或地址哈希即可打散映射恢复 `4` 路满并发。

## PCIe 三层包协议栈与现代芯片间互连

<!-- 大纲 PCIe 与芯片间高速互连 -->

![](fig/pcie_chip_interconnect.svg){width=69%}

SerDes 差分通道逐对恢复随路时钟消解多线偏斜；PCIe 依托重传与信用流控保无损，CXL 与 NVLink 拓展一致性内存池及多卡直连。

## PCIe 事务层净荷效率与信用流控窗口

```python
def calc_pcie_tlp_bandwidth(
    gt_per_s=32.0, lanes=16, encoding=(128, 130),
    payload_bytes=256, overhead_bytes=22, cpld_credits_bytes=None, rtt_ns=250.0,
):
    """核算 PCIe 物理层编码后带宽、事务层 TLP 净荷有效带宽及信用流控窗口限制下的非投递读吞吐。"""
    raw_gb_s = gt_per_s * (encoding[0] / encoding[1]) * lanes / 8.0
    posted_gb_s = raw_gb_s * (payload_bytes / (payload_bytes + overhead_bytes))
    eff_gb_s = (
        posted_gb_s if cpld_credits_bytes is None else min(posted_gb_s, cpld_credits_bytes / rtt_ns)
    )
    return round(raw_gb_s, 2), round(posted_gb_s, 2), round(eff_gb_s, 2)
```

`PCIe 5.0 x16` 编码后达 `63.02 GB/s`，`256 B` 投递写净荷达 `58.03 GB/s`；非投递读 `CplD` 信用池须覆盖带宽延迟积。
