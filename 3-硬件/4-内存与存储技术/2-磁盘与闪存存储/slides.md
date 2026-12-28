# 磁盘与闪存存储

## 本节逻辑脉络与核心问题

<!-- 大纲 磁记录磁盘与冷归档 -->

![](fig/roadmap.svg){width=74%}

围绕机械定位与非原地块擦除两道物理约束，本节依次剖析机械硬盘延迟调度、冗余阵列与纠删码网络、NAND 闪存并行架构及转换层垃圾回收与可靠性纠错。

## 温彻斯特盘片几何、三段延迟与冷归档

![](fig/hdd_latency_cscan.svg){width=73%}

机械盘单次访问叠加寻道、半圈旋转等待与扇区传输，致使随机小块与顺序大流相差逾六百倍；离线磁带与光盘凭零静态功耗和数十年寿命承载冷归档底座。

## 磁盘随机顺序吞吐核算与电梯磁道调度

::: {.并排 left=52%}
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

```python
def cscan_schedule(head, requests, max_track=199):
    """按单向循环扫描（C-SCAN）调度磁道请求，返回服务次序与磁头累计跨轨距离。"""
    upper = sorted(t for t in requests if t >= head)
    lower = sorted(t for t in requests if t < head)
    if not lower:
        dist = (upper[-1] - head) if upper else 0
        return upper, dist
    dist = (max_track - head) + max_track + lower[-1]
    return upper + lower, dist
```
:::

`7200 RPM` 盘随机 `4 KiB` 仅约 `79 IOPS`（`0.31 MiB/s`），顺序 `64 MiB` 达 `192.4 MiB/s`；`C-SCAN` 单向递增扫描并快速归零，消除边缘磁道饥饿。

## 冗余磁盘阵列、纠删码与存储网络分层

<!-- 大纲 冗余阵列与存储网络 -->

![](fig/raid_ec_san.svg){width=72%}

`RAID 5` 轮转散列奇偶校验消除单盘写热点，`(k+m)` 里德-所罗门纠删码以低空间开销容忍多节点失效；`NVMe-oF` 在 `SAN` 网络上兑现十微秒级远程裸块池化。

## RAID 5 小写读改写惩罚与单盘异或重建

::: {.并排 left=54%}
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

```python
def raid5_rebuild_missing(stripe_blocks, failed_idx):
    """利用同条带全部幸存盘块的按位异或重构失效单盘的数据或校验块。"""
    recovered = 0
    for idx, val in enumerate(stripe_blocks):
        if idx != failed_idx:
            recovered ^= val
    return recovered
```
:::

单块随机小写须按 $P'_0 = P_0 \oplus D_0 \oplus D'_0$ 先发 `2` 次物理读取旧块再发 `2` 次物理写落盘（合计 `4` 次物理盘访问）；单盘故障则由同条带幸存块异或无损重构。

## NAND 闪存多电平电压窗与三级并行架构

<!-- 大纲 闪存原理与固态并行 -->

![](fig/nand_ssd_arch.svg){width=72%}

电荷陷阱单元从 `SLC` 演进至 `TLC/QLC` 时电压保护窗急剧收窄，且读写按页、擦除按整块并禁止原地覆写；`NVMe SSD` 靠通道、裸片与平面三级并发兑现百万级 `IOPS`。

## 闪存转换层、ZNS 分区接口与 LDPC 纠错

<!-- 大纲 闪存转换层与可靠性 -->

![](fig/ftl_zns_reliability.svg){width=72%}

页级 `FTL` 将覆写转为异地追加并经垃圾回收再生空闲块；`NVMe ZNS` 分区顺序追加消除了双重写放大与大页表开销，`LDPC` 软硬判决分层译码抵御三大物理误码源。

## 页级异地追加更新、主机 TRIM 与写放大

::: {.并排 left=50%}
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
:::

每次覆写直接追加新空闲页并将旧物理页标为 `INVALID`；文件系统删文件时下发 `TRIM` 立即作废死页，在配套测试中将写放大系数 `WAF` 从 `1.7917` 压降至 `1.0917`。

## 贪心垃圾回收脏块挑选与有效页搬移

::: {.并排 left=48%}
```python
    def _select_victim(self):
        """贪心扫描已写满的封闭闪存块，返回残存有效页数量最少的待回收块编号。"""
        closed = [
            b for b in range(self.num_blocks)
            if b != self.cur_blk and b not in self.free_blocks and "FREE" not in self.states[b]
        ]
        return min(closed, key=lambda b: self.states[b].count("VALID"))
```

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
:::

贪心策略优先挑选残存有效页最少的已写满脏块以最小化内部搬移写开销，抄走残存有效页并刷新映射表后执行整块擦除，配合动静态磨损均衡摊平全盘擦写寿命。
