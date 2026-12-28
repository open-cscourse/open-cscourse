# 内核网络栈与数据中心网络

## 本节逻辑脉络与核心问题

<!-- 大纲 内核网络栈与旁路 -->

![](fig/roadmap.svg){width=74%}

百吉比特线速与微秒级机房交互要求突破传统协议栈与浅缓冲瓶颈，本节递进剖析内核 NAPI 通路、DPDK 与 XDP、Clos 胖树 DCTCP 及硬件卸载 RDMA。

## Linux 内核收包通路、NAPI 轮询与线速周期墙

![](fig/kernel_rx_napi.svg){width=71%}

多队列网卡经 RSS 哈希与 DMA 写环，NAPI 屏蔽硬中断改为按配额批量轮询防活锁；但 100G 小包每包仅 6.72 纳秒预算，两千余周期内核开销会耗尽多核算力。

## NAPI 配额轮询状态机与线速 CPU 周期预算核算

::: {.并排 left=49%}
```python
def per_packet_cpu_budget(line_rate_gbps, frame_bytes, cpu_ghz, cycles_per_pkt):
    """核算以太网线速包率、每包到达间隔及单核吞吐与所需核心数。"""
    wire_bytes = max(frame_bytes, 64) + 20  # 含 8B 前导码与 12B 帧间距
    line_mpps = (line_rate_gbps * 1e3) / (wire_bytes * 8.0)
    budget_ns = 1e3 / line_mpps
    core_mpps = (cpu_ghz * 1e3) / cycles_per_pkt
    needed_cores = math.ceil(line_mpps / core_mpps)
    return round(line_mpps, 2), round(budget_ns, 2), round(core_mpps, 2), needed_cores
```

```python
    def on_dma_arrival(self, batch_pkts):
        """网卡 DMA 写入接收环，仅在硬中断开启时触发一次中断并随即屏蔽本队列中断。"""
        self.rx_ring += batch_pkts
        if self.irq_enabled:
            self.hard_irqs += 1
            self.irq_enabled = False

    def poll_step(self):
        """软中断按配额批量取包，队列排空且未满配额时重新开启硬中断。"""
        done = min(self.rx_ring, self.budget)
        self.rx_ring -= done
        self.polled_pkts += done
        if done < self.budget and self.rx_ring == 0:
            self.irq_enabled = True
        return done
```
:::

100G 满载 64B 小包达 148.81 Mpps；NAPI 将突发百包收敛为单次硬中断加分批轮询，兼顾空闲低延迟与高负载零活锁。

## DPDK 用户态内核旁路与 eBPF / XDP 快路径对比

![](fig/dpdk_vs_xdp.svg){width=71%}

DPDK 凭 VFIO、IOMMU 大页映射与绑核忙等轮询达成单核 20 Mpps 零拷贝转发；XDP 在分配 `sk_buff` 前运行校验字节码，兼顾三千万包级过滤与内核协同。

## Clos 脊叶胖树拓扑、大象流碰撞与 DCTCP 治理

<!-- 大纲 数据中心网络与拥塞 -->

![](fig/clos_incast_dctcp.svg){width=71%}

脊叶与胖树拓扑以商用低端口交换机实现无阻塞全对分带宽；针对多对一同步扇入 Incast 打爆浅缓冲，DCTCP 在极浅队列阈值标记 ECN 并按比例平滑缩窗。

## 胖树无阻塞容量核算与 DCTCP 比例平滑缩窗

::: {.并排 left=49%}
```python
def fat_tree_capacity(k, port_gbps):
    """计算三层 k 元胖树拓扑的商用交换机总数、最大无阻塞主机数与全对分带宽（Tbps）。"""
    if k < 2 or k % 2 != 0:
        raise ValueError("k must be a positive even integer")
    num_switches = (5 * k * k) // 4
    max_hosts = (k ** 3) // 4
    bisection_tbps = ((max_hosts // 2) * port_gbps) / 1000.0
    return num_switches, max_hosts, round(bisection_tbps, 3)
```

```python
def dctcp_update_window(cwnd, alpha, marked_pkts, total_pkts, g=1.0 / 16.0):
    """按本轮 ECN 标记比例更新 DCTCP 拥塞估计因子 alpha 并平滑缩放拥塞窗口。"""
    frac = marked_pkts / max(total_pkts, 1)
    new_alpha = (1.0 - g) * alpha + g * frac
    if marked_pkts > 0:
        new_cwnd = max(2.0, cwnd * (1.0 - new_alpha / 2.0))
    else:
        new_cwnd = cwnd + 1.0
    return round(new_cwnd, 4), round(new_alpha, 4)
```
:::

64 端口交换机可按 1 比 1 全对分无阻塞互连 65536 台主机；DCTCP 按 $\text{cwnd}(1 - \alpha/2)$ 微调窗口，稳住微秒级浅队列并腾出缓冲抗微突发。

## RDMA 硬件卸载架构、单双边语义与 RoCEv2 协同

<!-- 大纲 RDMA 与无损以太网 -->

![](fig/rdma_qp_rocev2.svg){width=71%}

RDMA 将可靠传输层卸载至智能网卡 RNIC 并凭钉住内存密钥直通主存；RoCEv2 以浅水位 ECN 触发 DCQCN 端到端降速为主力，配合高水位 PFC 暂停帧兜底零丢包。

## RDMA 双边消息与单边零 CPU 参与硬件边界校验

::: {.并排 left=50%}
```python
    def handle_two_sided_send(self, payload):
        """处理双边 Send，消耗一条预投递 RQ 描述符并生成 CQE 通知远端 CPU。"""
        if not self.rq_wqes:
            raise RuntimeError("RNR NAK no pre-posted Recv WQE")
        rkey, offset, length = self.rq_wqes.pop(0)
        if len(payload) > length:
            raise ValueError("Send payload exceeds Recv WQE buffer")
        mr = self.mrs[rkey]
        mr["buf"][offset:offset + len(payload)] = payload
        self.cpu_recv_cqes += 1
```

```python
    def rdma_write(self, remote_va, rkey, payload):
        """单边 RDMA Write，网卡硬件核验 rkey 与地址边界后直写内存，远端 CPU 零参与。"""
        mr = self.mrs.get(rkey)
        if mr is None:
            raise PermissionError("Remote access error invalid rkey")
        offset = remote_va - mr["va"]
        if offset < 0 or offset + len(payload) > len(mr["buf"]):
            raise PermissionError("Remote access error VA out of MR bounds")
        mr["buf"][offset:offset + len(payload)] = payload
```
:::

双边 Send 需远端 CPU 预投递接收描述符适合传控制元数据，单边 Write 由远端网卡核验 `rkey` 与边界后经 DMA 直写主存且远端 CPU 零参与。

## RoCEv2 源端网卡 DCQCN 速率调节状态机实现

::: {.并排 left=48%}
```python
    def __init__(self, line_gbps=100.0, g=1.0 / 16.0, ai_gbps=5.0):
        self.line_gbps = line_gbps
        self.cur_gbps = line_gbps
        self.target_gbps = line_gbps
        self.alpha = 1.0  # DCQCN 规范初始置 1 以抑制满线速起跑微突发
        self.g = g
        self.ai_gbps = ai_gbps
```

```python
    def step(self, cnp_received):
        """收到 CNP 时按 alpha 乘法降速，无 CNP 周期衰减 alpha 并向目标线速平滑恢复。"""
        if cnp_received:
            self.target_gbps = self.cur_gbps
            self.alpha = (1.0 - self.g) * self.alpha + self.g
            self.cur_gbps = max(1.0, self.cur_gbps * (1.0 - self.alpha / 2.0))
        else:
            self.alpha = (1.0 - self.g) * self.alpha
            self.target_gbps = min(self.line_gbps, self.target_gbps + self.ai_gbps)
            self.cur_gbps = min(self.line_gbps, 0.5 * (self.cur_gbps + self.target_gbps))
        return round(self.cur_gbps, 3)
```
:::

浅水位 ECN 触发接收网卡回传 CNP，驱动源端网卡在触及 PFC 暂停水位前提前平滑限速，规避拥塞树扩散、环路死锁与暂停风暴。
