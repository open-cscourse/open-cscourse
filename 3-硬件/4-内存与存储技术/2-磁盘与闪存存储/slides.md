# 磁盘与闪存存储

## 温彻斯特磁盘三段延迟与电梯调度

<!-- 大纲 磁盘几何与电梯调度 -->

![](fig/hdd_latency_cscan.svg){width=64%}

机械硬盘单次物理访问串行叠加寻道、半圈旋转等待与扇区传输，毫秒级机械定位开销导致随机小块与顺序大流带宽相差逾六百倍。单向循环扫描沿磁道号递增方向服务并触边快速归零，消除磁臂往返空跑与边缘柱面饥饿，下方冷归档层则由离线零静态功耗的磁带库与光盘库承接。

## 磁盘三段串行延迟与吞吐定量核算

```python
def hdd_io_metrics(size_bytes, rpm=7200, seek_ms=8.5, xfer_mib_s=200.0):
    """按寻道、半圈旋转等待与扇区传输三段模型计算单次磁盘 I/O 延迟、IOPS 与有效带宽。"""
    rot_ms = 0.5 * (60000.0 / rpm)
    mib = size_bytes / (1024.0 * 1024.0)
    xfer_ms = (mib / xfer_mib_s) * 1000.0
    total_ms = seek_ms + rot_ms + xfer_ms
    iops = 1000.0 / total_ms
    eff_mib_s = mib / (total_ms / 1000.0)
    return round(total_ms, 4), round(iops, 2), round(eff_mib_s, 4)
```

在 7200 RPM 与 8.5 ms 寻道条件下，随机 4 KiB 访问仅交付 78.83 IOPS（0.31 MiB/s），而顺序 64 MiB 传输带宽高达 192.38 MiB/s。结合单向循环扫描将五项跨轨请求行程从 610 轨压至 378 轨，文件系统连续盘区与数据库顺序预写日志得以避开随机寻道悬崖。

## 冗余阵列轮转校验、重建风险与纠删码

<!-- 大纲 冗余阵列与存储网络 -->

![](fig/raid_ec_rebuild.svg){width=64%}

RAID 5 将奇偶校验块轮转分布于各成员盘以消除单一校验盘写热点，但单盘容量突破 20 TB 后十余小时的重建扫描极易遭遇不可恢复读错误或双盘并发失效。单机双校验 RAID 6 与跨机架 $(k+m)$ 里德-所罗门纠删码以低空间冗余换取多故障容忍，配合基于 RDMA 的 NVMe-oF 存储区域网络实现十微秒级远程裸块池化。

## RAID 5 小写读改写惩罚代码模型

```python
def raid5_small_write(stripe_blocks, data_idx, parity_idx, new_val):
    """模拟 RAID 5 单块小写读改写闭环，返回更新后条带及物理读、物理写次数。"""
    old_data = stripe_blocks[data_idx]
    old_parity = stripe_blocks[parity_idx]
    phys_reads = 2
    new_parity = old_parity ^ old_data ^ new_val
    updated = list(stripe_blocks)
    updated[data_idx] = new_val
    updated[parity_idx] = new_parity
    phys_writes = 2
    return updated, phys_reads, phys_writes
```

未凑满整行条带的单块随机小写须按 $P'_0 = P_0 \oplus D_0 \oplus D'_0$ 先发起 2 次物理预读再发起 2 次物理回写，将 1 次逻辑写放大为 4 次物理盘访问。唯有聚合满条带写才能省去预读，单块盘损坏时则并发读取同条带其余幸存块按位异或即可无损还原。

## NAND 闪存多电平阈值电压与页块物理层级

<!-- 大纲 闪存机理与并行架构 -->

![](fig/nand_vth_hierarchy.svg){width=64%}

电荷陷阱晶体管通过高压福勒-诺德海姆量子隧穿注入或抽离电子，从单比特 SLC 演进至三比特 TLC 与四比特 QLC 时相邻阈值电压保护窗收窄，致使步进编程变慢且擦写周期寿命降至百至千次。阵列电路决定了读取与编程按数 KiB 的闪存页执行，而擦除必须按共享衬底阱的数 MiB 闪存块原子执行，且擦除前严禁原地覆写。

## NVMe 多核无锁队列与三级硬件并行架构

![](fig/ssd_parallel_nvme.svg){width=64%}

前端 NVMe 协议允许每颗 CPU 核心绑定独立无锁提交与完成深队列直通 PCIe 链路，盘上板载 DRAM 常驻映射表并依托掉电保护电容防止意外断电撕裂元数据。后端控制器经 8 至 16 条独立闪存通道并联多颗交错裸片与多平面并发寄存器，以数百路空间并行掩盖单页数十至数百微秒的个体访问延迟。

## 闪存转换层页级映射、异地追加与主机 TRIM

<!-- 大纲 闪存转换层与分区解耦 -->

![](fig/ftl_l2p_outofplace.svg){width=64%}

页级闪存转换层维护逻辑至物理页映射表，把每次逻辑块覆写重定向至当前活跃空闲块尾部顺序追加编程，并将原物理页标为失效。操作系统删除文件时下发 TRIM 或 Deallocate 命令可即时解除死页映射，同时约 1000 比 1 的页表容量开销催生了按需缓存热表项的 DFTL 机制。

## 页级异地追加更新代码实现

```python
    def write_lba(self, lba, payload):
        """执行主机逻辑页异地写入，空闲块不足预留阈值时自动触发贪心垃圾回收。"""
        if self.cur_blk is None or len(self.free_blocks) == 0:
            self.collect_garbage()
        if lba in self.l2p:
            old_b, old_p = self.l2p[lba]
            self.states[old_b][old_p] = "INVALID"
        self.host_writes += 1
        self._append_phys_page(lba, payload)
```

`write_lba` 在空闲块耗尽时先触发贪心垃圾回收以腾出周转空间。随后将既有逻辑页关联的旧物理页原地标记为 `"INVALID"`，并在当前活跃空闲块尾部顺序追加写入新数据页与更新映射表。

## 主机 TRIM 解分配与写放大核算实现

```python
    def trim_lba(self, lba):
        """响应主机 TRIM 通知，立即将目标逻辑页关联的物理页标记为失效以省去无效搬移。"""
        if lba in self.l2p:
            old_b, old_p = self.l2p.pop(lba)
            self.states[old_b][old_p] = "INVALID"

    def waf(self):
        """计算累计写放大系数 WAF（物理闪存总写入页数除以主机逻辑写入页数）。"""
        return round(self.flash_writes / self.host_writes, 4) if self.host_writes else 1.0
```

`trim_lba` 在文件系统删除文件当下立即解除映射并将物理页标为 `"INVALID"`，避免黑盒 FTL 将已删死页当作有效数据反复抢救。在 32 页热点覆写实验中，启用 `trim_lba` 将垃圾回收搬移量从 95 页压降至 11 页，写放大系数从 1.7917 降至 1.0917。

## 贪心垃圾回收有效页搬移与写放大推导

![](fig/ftl_gc_waf.svg){width=64%}

当空闲块跌破水位时，贪心垃圾回收挑选残存有效页数量 $v$ 最少的封闭脏块，将其有效页抄写至周转空闲块并刷新映射表后再执行整块擦除。每次回收净释放 $P - v$ 个新空闲页却付出 $P$ 页物理写入，稳态写放大满足 $\text{WAF} \approx \frac{P}{P - v}$，依赖 7% 至 28% 预留空间与磨损均衡共同延长整盘寿命。

## 贪心垃圾回收有效页搬移与整块擦除实现

```python
    def collect_garbage(self):
        """搬移待回收脏块中的残存有效页，完成后整块擦除回收到空闲池。"""
        victim = self._select_victim()
        for p in range(self.ppb):
            if self.states[victim][p] == "VALID":
                self.states[victim][p] = "INVALID"
                self.gc_moved += 1
                self._append_phys_page(self.p2l[victim][p], self.data[victim][p])
        self.states[victim] = ["FREE"] * self.ppb
        self.data[victim] = [None] * self.ppb
        self.p2l[victim] = [None] * self.ppb
        self.erases[victim] += 1
        self.free_blocks.append(victim)
```

`_select_victim` 扫描封闭块并挑选残存 `"VALID"` 页最少的脏块以最小化单次抄写开销。`collect_garbage` 依据反向索引 `p2l` 迁出全部残存有效页后整块擦除回空闲池，并累加各块擦除计数以驱动动静态磨损均衡。

## 分区命名空间 ZNS 软硬件解耦架构

![](fig/zns_zone_append.svg){width=64%}

上层 LSM-tree 键值引擎穿过传统随机块接口写入黑盒 FTL 时，不同存活周期的追加流混入同一物理擦除超块，诱发“日志叠日志”双重写放大与垃圾回收尾延迟毛刺。NVMe ZNS 导出对齐物理超块的纯顺序写指针追加分区，交由主机按数据生命周期分流并显式整区重置，使设备端写放大收敛至 1.0 且省去数 GiB 板载 DRAM 页表。

## 持久存储介质定量权衡与 LDPC 分层纠错

| 介质与架构 | 随机读延迟 | 写入与擦除约束 | 核心容错与优化机制 |
| --- | --- | --- | --- |
| TLC/QLC NVMe SSD | 40 至 90 微秒 | 页编程、块擦除、禁原地写 | 三级硬件并行、页级 FTL、TRIM、LDPC |
| ZNS 分区固态硬盘 | 40 至 70 微秒 | 区内写指针顺序追加与重置 | 主机分流、免设备 GC 与大页表 DRAM |
| 7200 RPM 机械硬盘 | 约 12.7 毫秒 | 扇区原地覆写、寻道旋转墙 | 顺序日志、C-SCAN 调度、RAID 6 纠删码 |
| LTO 磁带与蓝光库 | 30 至 90 秒 | 流式追加或一次写防篡改 | 离线零静态功耗、物理气隙、数十年寿命 |

针对擦写氧化层损伤、同块读干扰右移与静置电荷泄漏左移三大误码源，闪存控制器常态下单次采样执行微秒级 LDPC 硬判决快读。老化页面硬判决失败时，控制器围绕电压谷底多次微调重采样提取对数似然比软置信度，经迭代消息传递恢复数据。
