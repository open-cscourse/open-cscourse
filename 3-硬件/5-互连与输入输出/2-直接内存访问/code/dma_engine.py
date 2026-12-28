"""3.5.2 直接内存访问（DMA）配套教学示意模型。

涵盖五项核心机制
1. 编程输入输出（PIO）与直接内存访问（DMA）的延迟、吞吐与处理器核占用率定量对比
2. 分散聚集描述符（SGL）与提交队列/完成队列（SQ/CQ）双环形缓冲及相位翻转位（Phase Bit）
3. 非一致性写回缓存下的双向陈旧数据隐患及显式刷回（Clean）与失效（Invalidate）同步
4. 输入输出内存管理单元（IOMMU）按设备标识符隔离的设备虚拟地址（IOVA）页表翻译与越界拦截
5. AXI4 总线 4 KiB 边界突发切分与面向张量分块预取的二维步长（2D Stride）搬运引擎
"""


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


class SqCqDmaRing:
    """支持分散聚集列表（SGL）与完成队列相位翻转位（Phase Bit）的双环形队列模型。"""

    def __init__(self, dram, ring_size=4):
        self.dram = dram
        self.size = ring_size
        self.sq = [None] * ring_size
        self.sq_head = 0
        self.sq_tail = 0
        self.doorbell_tail = 0
        self.cq = [{"req_id": -1, "bytes": 0, "phase": 0} for _ in range(ring_size)]
        self.cq_tail = 0
        self.dev_phase = 1
        self.cq_head = 0
        self.cpu_phase = 1

    def stage_sgl(self, req_id, sgl):
        """CPU 向提交队列尾部写入一条分散聚集描述符，暂不敲响门铃。"""
        nxt = (self.sq_tail + 1) % self.size
        if nxt == self.sq_head:
            raise RuntimeError("SQ ring full")
        self.sq[self.sq_tail] = (req_id, list(sgl))
        self.sq_tail = nxt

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


class NonCoherentCacheSim:
    """刻画 CPU 私有写回缓存与绕过缓存的 DMA 主存直访之间的双向陈旧数据隐患。"""

    def __init__(self, mem_bytes=1024, line_bytes=64):
        self.dram = bytearray(mem_bytes)
        self.line_bytes = line_bytes
        self.cache = {}  # line_base -> [dirty_bool, bytearray(line_bytes)]

    def _fetch_line(self, line_base):
        if line_base not in self.cache:
            raw = self.dram[line_base : line_base + self.line_bytes]
            self.cache[line_base] = [False, bytearray(raw)]
        return self.cache[line_base]

    def cpu_write(self, addr, data):
        """CPU 写入写回式缓存，仅置脏位而不立即更新底层 DRAM。"""
        for idx, b_val in enumerate(data):
            cur = addr + idx
            base = (cur // self.line_bytes) * self.line_bytes
            entry = self._fetch_line(base)
            entry[0] = True
            entry[1][cur - base] = b_val

    def cpu_read(self, addr, length):
        """CPU 经缓存读取数据，若缓存行已驻留则直接命中返回。"""
        out = bytearray(length)
        for idx in range(length):
            cur = addr + idx
            base = (cur // self.line_bytes) * self.line_bytes
            out[idx] = self._fetch_line(base)[1][cur - base]
        return bytes(out)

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

    def dma_tx_read_dram(self, addr, length):
        """外设 DMA 发送引擎绕过 CPU 缓存直接从 DRAM 取数。"""
        return bytes(self.dram[addr : addr + length])

    def dma_rx_write_dram(self, addr, payload):
        """外设 DMA 接收引擎绕过 CPU 缓存直接将报文写入 DRAM。"""
        self.dram[addr : addr + len(payload)] = payload


class SimpleIommu:
    """按设备请求者标识符隔离的 IOMMU 页表翻译与读写权限检查模型。"""

    def __init__(self, page_bytes=4096):
        self.page_bytes = page_bytes
        self.io_pt = {}  # (dev_id, iova_vpn) -> (pa_pfn, perm_str)

    def map_page(self, dev_id, iova, pa, perm="RW"):
        """为指定外设建立单个页面的 IOVA 到物理页帧映射与访问权限。"""
        if iova % self.page_bytes != 0 or pa % self.page_bytes != 0:
            raise ValueError("unaligned page address")
        self.io_pt[(dev_id, iova // self.page_bytes)] = (pa // self.page_bytes, perm)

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


def dma_copy_2d_stride(dram, scratchpad, src_base, dst_base, x_bytes, y_rows, src_stride, dst_stride):
    """硬件二维步长 DMA 将主存行主序大矩阵中的子分块紧凑搬移至片上暂存器。"""
    for row in range(y_rows):
        s_off = src_base + row * src_stride
        d_off = dst_base + row * dst_stride
        scratchpad[d_off : d_off + x_bytes] = dram[s_off : s_off + x_bytes]
    return y_rows * x_bytes
