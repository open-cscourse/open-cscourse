# 内核网络栈与数据中心网络

## 内核网络收包路径与百吉比特周期墙

<!-- 大纲 单机网络栈与内核旁路 -->

![](fig/kernel_rx_napi.svg){width=64%}

多队列网卡经五元组哈希写环后，借新应用程序接口屏蔽硬中断转配额轮询防活锁。100 Gb/s 最小帧间隔仅 6.72 ns 合 20 周期，两千余周期内核栈开销会迅速耗尽多核算力。

## NAPI 配额轮询与线速周期预算核算

::: {.并排 left=55%}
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

100 Gb/s 满载 64 B 最小帧（含 20 B 物理层前导码与帧间距）包率高达 148.81 Mpps，3.0 GHz 单核按每包 2400 周期计仅处理 1.25 Mpps，需耗用 120 颗物理核心。

NAPI 将连续突发帧收敛为首包单次硬中断加多轮 `budget = 64` 软中断批处理，队列排空后才重开硬中断，兼顾空闲低延迟与满载零活锁。
:::

## 网卡分段聚合卸载与零拷贝文件传输

![](fig/tso_gro_sendfile.svg){width=64%}

发送端分段卸载与接收端通用接收聚合通过单次遍历 64 KiB 超大段，将大流协议栈固定开销摊薄四十余倍。系统调用 `sendfile` 配合分散聚集直接内存访问省去两次用户态拷贝，但难以消除动态小包的单包分配成本。

## eBPF 与 XDP 驱动早钩子可编程快路径

![](fig/ebpf_xdp_hook.svg){width=64%}

快速数据通路在网卡驱动分配 `sk_buff` 之前运行经验证器审查与即时编译的原生机器码，单包仅约 90 周期。程序凭 `XDP_DROP` 与 `XDP_TX` 实现单核三千万包级抗洪泛与四层负载均衡，并借 `XDP_PASS` 协同内核栈。

## DPDK 用户态内核旁路与轮询模式驱动

![](fig/dpdk_pmd_bypass.svg){width=64%}

数据平面开发套件借虚拟功能输入输出与输入输出内存管理单元，将网卡寄存器及大页缓冲池 `rte_mempool` 安全直映用户态。独占绑核轮询驱动配合无锁环 `rte_ring` 彻底消除中断、切换与拷贝，实现单核 20 Mpps 零拷贝转发。

## 叶脊胖树无阻塞拓扑与扇入微突发崩溃

<!-- 大纲 数据中心拓扑与拥塞控制 -->

![](fig/clos_ecmp_incast.svg){width=64%}

叶脊与胖树拓扑以统一商用低端口交换机构建 1 比 1 无阻塞全对分带宽，承载占比逾七成的机房东西向流量。静态等价多路径易致大象流哈希碰撞，多对一同步扇入则会在微秒内填满叶交换机浅缓冲触发重传超时崩溃。

## 胖树无阻塞规模核算与大象流选路对比

::: {.并排 left=55%}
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

三层 $k$ 元胖树仅用 $\frac{5}{4}k^2$ 台同规格 $k$ 端口商用交换机，即可无阻塞互连 $\frac{k^3}{4}$ 台主机；取 $k = 64$、单口 100 Gb/s 时，5120 台交换机可提供 3276.8 Tb/s 全对分带宽。

针对五元组静态哈希引发的百吉比特大象流碰撞，工程上借助流片切分、逐包喷洒或交换芯片队列感知的自适应选路将负载均匀摊平至空闲脊链路。
:::

## 数据中心 TCP 浅阈值标记与比例平滑缩窗

![](fig/dctcp_ecn_window.svg){width=64%}

数据中心传输控制协议在交换机极浅队列阈值处提前打显式拥塞标记，留出九成空闲共享缓冲吸收扇入微突发。发送端按标记占比平滑更新拥塞因子 $\alpha$ 并按 $(1 - \alpha / 2)$ 比例微调窗口，兼顾微秒级浅队列与满吞吐。

## RDMA 硬件卸载架构与 RoCEv2 双水位无损流控

<!-- 大纲 RDMA 卸载与无损以太网 -->

![](fig/rdma_qp_rocev2.svg){width=64%}

远程直接内存访问将可靠传输层固化卸载至智能网卡，凭钉住内存区域密钥与用户态队列对实现微秒级跨机内存直通。第二版融合以太网基于 UDP 4791 端口封装，依靠浅水位量化拥塞通知主动调速与高水位优先级暂停保底协同保障零丢包。

## RDMA 单边零处理器直写与硬件密钥边界核验

::: {.并排 left=55%}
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

双边通信要求远端处理器预先在接收队列投递描述符并经完成队列感知消息到达，适合传输短控制指令以及握手交换虚拟基址与 `rkey`。

单边直接读写由远端智能网卡独自查页表核验 `rkey` 与注册内存区域上下界后发起总线传输，远端操作系统与处理器核心全程零参与、零缓存干扰。
:::

## RoCEv2 源端网卡 DCQCN 硬件速率调节状态机

::: {.并排 left=55%}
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

交换机在远低于暂停阈值 $X_{\text{off}}$ 的浅水位标记显式拥塞，驱动接收网卡硬件合并回发高优先级拥塞通知分组，令源端网卡提前按 $(1 - \alpha / 2)$ 乘法降速。

端到端浅水位主动限速赶在触发逐跳优先级暂停帧之前稳住浅队列，既守住硬件按序重传所需的零丢包底线，又规避拥塞树蔓延与环状死锁。
:::
