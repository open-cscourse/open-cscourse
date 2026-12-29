# 直接内存访问

## PIO 逐字搬运瓶颈与总线主控卸载
<!-- 大纲 总线主控卸载与周期窃取 -->

![](fig/pio_vs_dma_path.svg){width=64%}

不可缓存 MMIO 读取受制于约 250 ns 的跨总线往返停顿，单核逐字搬运极限吞吐仅 32 MB/s 且耗尽整颗处理器核心。独立 DMA 引擎接管总线主控权后直接在外设与 DRAM 之间发起 64 B 至 256 B 宽突发传输，将算力核心从数据通路中彻底解耦。

## 三阶段卸载时间线与总线周期窃取

![](fig/dma_protocol_timeline.svg){width=64%}

完整 DMA 传输浓缩为门铃启动、后台自主突发与单次完成中断三个阶段，处理器仅在首尾介入约 1.40 us。周期窃取机制令 DMA 每传完一笔短突发便主动让出仲裁槽位，在维持接近峰值带宽的同时避免阻塞处理器的末级缓存缺失访存。

## PIO 与 DMA 吞吐延迟定量账本

::: {.并排 left=55%}
```python
    num_words = (total_bytes + word_bytes - 1) // word_bytes
    pio_wall_ns = num_words * pio_roundtrip_ns
    dma_xfer_ns = total_bytes / link_bw_gbps
    dma_cpu_ns = dma_setup_ns + dma_irq_ns
    dma_wall_ns = dma_cpu_ns + dma_xfer_ns
    return {
        "pio_wall_ns": round(pio_wall_ns, 2), "dma_wall_ns": round(dma_wall_ns, 2),
        "dma_cpu_ns": round(dma_cpu_ns, 2), "wall_speedup": round(pio_wall_ns / dma_wall_ns, 2),
        "cpu_saved_ratio": round(1.0 - dma_cpu_ns / pio_wall_ns, 6),
    }
```

| 传输规模 | PIO 耗时 | DMA 耗时 | 核介入 | 加速比 |
|---|---|---|---|---|
| 4 KiB | 128.00 us | 1.99 us | 1.40 us | 64.48 倍 |
| 1 MiB | 32.77 ms | 151.20 us | 1.40 us | 216.72 倍 |
| 16 B | 0.50 us | 1.40 us | 1.40 us | 内联直写优 |
:::

搬运 1 MiB 数据块时 DMA 端到端提速 216.72 倍并释放逾 99.995% 处理器周期。数十字节以内的短命令则直接内联进门铃写事务以省去描述符与中断开销。

## 物理页碎片与分散聚集描述符表
<!-- 大纲 分散聚集与无锁双环队列 -->

![](fig/scatter_gather_sgl.svg){width=64%}

进程虚拟空间连续的大块缓冲区经操作系统页表映射后往往散落在碎片化的非连续 DRAM 物理页帧上。主存中的分散聚集列表记录各段物理基址与长度，引导 SG-DMA 硬件单次门铃自动跨页读取拼帧，免除内核中转复制与逐页中断。

## 生产者消费者双环形队列与相位翻转

![](fig/sq_cq_ring.svg){width=64%}

高速外设为每颗处理器核心独立绑定提交队列 SQ 与完成队列 CQ，驱动在可缓存主存连续填好多条描述符后仅写一次 MMIO 门铃。完成项内嵌 1 比特相位翻转位，每次回绕越过 0 号槽位时双方将期望相位取反，无需清零旧表项即可精准辨识新完成记录。

## 门铃批处理与免清零完成环轮询

::: {.并排 left=55%}
```python
        self.doorbell_tail = self.sq_tail
        while self.sq_head != self.doorbell_tail:
            req_id, sgl = self.sq[self.sq_head]
            self.sq_head = (self.sq_head + 1) % self.size
            moved = 0
            for src_pa, dst_pa, length in sgl:
                self.dram[dst_pa : dst_pa + length] = self.dram[src_pa : src_pa + length]
                moved += length
            self.cq[self.cq_tail] = {"req_id": req_id, "bytes": moved, "phase": self.dev_phase}
            self.cq_tail = (self.cq_tail + 1) % self.size
            if self.cq_tail == 0:
                self.dev_phase ^= 1
```

```python
        done = []
        while self.cq[self.cq_head]["phase"] == self.cpu_phase:
            cqe = self.cq[self.cq_head]
            done.append((cqe["req_id"], cqe["bytes"]))
            self.cq_head = (self.cq_head + 1) % self.size
            if self.cq_head == 0:
                self.cpu_phase ^= 1
        return done
```
:::

门铃批处理将不可缓存 PCIe 写开销均摊至整批请求。配合中断合并与内核软中断轮询，百万级 IOPS 下的单包控制成本可压缩至数十个时钟周期。

## 私有写回缓存竞态与硬件一致性窥探
<!-- 大纲 缓存同步、IOMMU 与片上引擎 -->

![](fig/cache_coherence_sync.svg){width=64%}

非一致性平台上外设绕过处理器私有写回缓存直访 DRAM，驱动必须在发送敲门铃前刷回脏行、在接收读取前按缓存行对齐作废旧副本。服务器平台则依托片上目录窥探与 DDIO 技术将收包直接注入共享末级缓存，彻底省去软件刷缓存开销。

## IOMMU 设备侧地址转换与越界隔离

![](fig/iommu_isolation.svg){width=64%}

IOMMU 依据互连硬件强制附加的请求者标识符定位外设专属的独立 I/O 页表，将受控的设备虚拟地址 IOVA 转换为真实物理地址并核验读写权限。该硬件隔离层既能把碎片物理页重映射为连续 IOVA，又能安全支撑用户态直通零拷贝并阻断越界篡改内核的 DMA 攻击。

## 显式刷洗作废原语与 IOVA 权限核验

::: {.并排 left=55%}
```python
        start = (addr // self.line_bytes) * self.line_bytes
        for base in range(start, addr + length, self.line_bytes):
            if base in self.cache and self.cache[base][0]:
                self.dram[base : base + self.line_bytes] = self.cache[base][1]
                self.cache[base][0] = False
```

```python
        vpn, offset = divmod(iova, self.page_bytes)
        entry = self.io_pt.get((dev_id, vpn))
        if entry is None:
            raise PermissionError(f"IOMMU unmapped fault dev={dev_id} iova={hex(iova)}")
        pfn, perm = entry
        if access not in perm:
            raise PermissionError(f"IOMMU permission fault dev={dev_id} access={access}")
        return pfn * self.page_bytes + offset
```
:::

发送前刷回脏行与接收后作废旧缓存消除了主存视图偏差。IOMMU 按设备号隔离的 `translate` 核验从硬件根端口守住了物理主存安全边界。

## 片上 DMA 双接口微结构与二维双缓冲

![](fig/dma_engine_2d.svg){width=64%}

片上引擎通过 32 位轻量从接口接收配参，依靠 128 至 512 位宽 AXI4 主接口连续拍发多笔在途未决事务填满带宽延迟积。弹性 FIFO 与字节桶形移位器无损拼接非对齐字节流，二维步长计数器则驱动片上 SRAM 乒乓双缓冲在后台并行预取下一张量子块。

## 4 KiB 突发切分与二维步长张量提取

::: {.并排 left=55%}
```python
    bursts = []
    cur_addr, rem = start_addr, total_bytes
    max_burst_bytes = beat_bytes * max_beats
    while rem > 0:
        dist_to_4k = boundary - (cur_addr % boundary)
        chunk = min(rem, max_burst_bytes, dist_to_4k)
        bursts.append((cur_addr, chunk))
        cur_addr += chunk
        rem -= chunk
    return bursts
```

```python
    for row in range(y_rows):
        s_off = src_base + row * src_stride
        d_off = dst_base + row * dst_stride
        scratchpad[d_off : d_off + x_bytes] = dram[s_off : s_off + x_bytes]
    return y_rows * x_bytes
```
:::

硬件突发切分器严守 AXI 协议禁止跨越 4 KiB 从设备译码边界的铁律。二维步长引擎将跨行距的子矩阵紧凑搬入暂存器双缓冲以隐藏百纳秒级主存延迟。
