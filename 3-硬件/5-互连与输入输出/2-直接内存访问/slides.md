# 直接内存访问

## 本节逻辑脉络与核心问题

<!-- 大纲 PIO 瓶颈与总线主控原理 -->

![](fig/roadmap.svg){width=74%}

高吞吐外设依托独立总线主设备接管成块数据搬移。本节依次剖析主控四步握手、分散聚集双环队列、缓存一致性与 IOMMU 隔离及引擎微结构。

## PIO 逐字中转瓶颈与 DMA 四步主控闭环

![](fig/pio_vs_dma.svg){width=68%}

不可缓存 MMIO 往返将单核 PIO 吞吐锁死在数十兆字节每秒；DMA 仅在首尾敲门铃与响应单次中断，配合周期窃取兼顾高带宽与低访存抖动。

## PIO 与 DMA 延迟吞吐及核占用定量核算

```python
def compare_pio_vs_dma(total_bytes, word_bytes=8, pio_roundtrip_ns=250.0,
                       dma_setup_ns=600.0, dma_irq_ns=800.0, link_bw_gbps=7.0):
    """定量对比 PIO 逐字搬运与 DMA 突发传输的总耗时、CPU 占用时间及加速比。"""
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

搬运 `1 MiB` 数据块时，DMA 将总耗时从 `32.77 ms` 缩短至 `151.20 us`（提速 `216.72` 倍），处理器核介入耗时仅 `1.40 us`（低于 `1%`）。

## 物理页碎片、分散聚集与无锁双环队列

<!-- 大纲 分散聚集与双环描述符队列 -->

![](fig/sg_ring_queue.svg){width=67%}

分散聚集描述符表跨离散物理页一次聚合成帧；每核绑定的 SQ 与 CQ 双环形缓冲配合批量门铃及回绕相位翻转位消除锁争用与 MMIO 轮询。

## 门铃批处理与完成队列相位翻转位

::: {.并排 left=54%}
```python
    def ring_doorbell_and_run(self):
        """CPU 批量写一次门铃寄存器，DMA 引擎顺序消费全部待处理 SGL 并翻转回绕相位。"""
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
    def poll_completions(self):
        """CPU 仅凭主存中完成项的相位位匹配收割完成状态，无需设备清零旧表项。"""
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

每次越过 `0` 号槽回绕时双方独立翻转期望相位，处理器纯读主存即可精准区分新完成项与上圈旧项。

## 非一致性缓存隐患与 IOMMU 地址隔离

<!-- 大纲 缓存一致性与 IOMMU 隔离 -->

![](fig/coherence_iommu.svg){width=66%}

绕过私有写回缓存会诱发收发双向陈旧数据错乱；IOMMU 按不可伪造的设备号查独立 I/O 页表翻译 IOVA，兼顾用户态零拷贝与防 DMA 攻击。

## 显式刷缓存同步与 IOVA 页表权限核验

::: {.并排 left=48%}
```python
    def clean_range(self, addr, length):
        """外设发送前由驱动显式刷回脏缓存行至 DRAM（DMA_TO_DEVICE）。"""
        start = (addr // self.line_bytes) * self.line_bytes
        for base in range(start, addr + length, self.line_bytes):
            if base in self.cache and self.cache[base][0]:
                self.dram[base : base + self.line_bytes] = self.cache[base][1]
                self.cache[base][0] = False

    def invalidate_range(self, addr, length):
        """外设接收后由驱动显式作废缓存行以强制重读 DRAM（DMA_FROM_DEVICE）。"""
        start = (addr // self.line_bytes) * self.line_bytes
        for base in range(start, addr + length, self.line_bytes):
            self.cache.pop(base, None)
```

```python
    def translate(self, dev_id, iova, access="R"):
        """拦截外设 DMA 事务，核验设备身份、页表命中与读写权限并返回物理地址。"""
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

发送门铃前执行 `Clean` 刷回脏行，收包中断后执行 `Invalidate` 作废旧副本；IOMMU 当场拦截跨设备与越权写请求。

## 片上 DMA 双接口微结构与二维步长预取

<!-- 大纲 DMA 引擎微结构与二维分块 -->

![](fig/dma_microarch.svg){width=68%}

窄从口接收配参，宽 AXI4 主口多笔在途突发填满带宽延迟积；弹性 FIFO 与桶形移位器拼接非对齐字节，二维步长引擎驱动暂存器双缓冲。

## AXI 边界突发切分与二维步长张量搬运

::: {.并排 left=52%}
```python
def split_axi_bursts(start_addr, total_bytes, beat_bytes=16, max_beats=16, boundary=4096):
    """将长传输按 AXI4 最大突发拍数与 4 KiB 地址边界切分为合法突发事务列表。"""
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
def dma_copy_2d_stride(dram, scratchpad, src_base, dst_base, x_bytes, y_rows, src_stride, dst_stride):
    """硬件二维步长 DMA 将主存行主序大矩阵中的子分块紧凑搬移至片上暂存器。"""
    for row in range(y_rows):
        s_off = src_base + row * src_stride
        d_off = dst_base + row * dst_stride
        scratchpad[d_off : d_off + x_bytes] = dram[s_off : s_off + x_bytes]
    return y_rows * x_bytes
```
:::

硬件切分器严守 `4 KiB` 从设备译码边界，二维嵌套计数器跨步提取矩阵子块装入乒乓缓冲以隐藏主存延迟。
