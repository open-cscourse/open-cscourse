"""3.4.2 磁盘与闪存存储教学示意代码（机械盘延迟调度、RAID 5 校验与页级 FTL 垃圾回收模型）。"""


def hdd_io_metrics(size_bytes, rpm=7200, seek_ms=8.5, xfer_mib_s=200.0):
    """按寻道、半圈旋转等待与扇区传输三段模型计算单次磁盘 I/O 延迟、IOPS 与有效带宽。"""
    rot_ms = 0.5 * (60000.0 / rpm)
    mib = size_bytes / (1024.0 * 1024.0)
    xfer_ms = (mib / xfer_mib_s) * 1000.0
    total_ms = seek_ms + rot_ms + xfer_ms
    iops = 1000.0 / total_ms
    eff_mib_s = mib / (total_ms / 1000.0)
    return round(total_ms, 4), round(iops, 2), round(eff_mib_s, 4)


def cscan_schedule(head, requests, max_track=199):
    """按单向循环扫描（C-SCAN）调度磁道请求，返回服务次序与磁头累计跨轨距离。"""
    upper = sorted(t for t in requests if t >= head)
    lower = sorted(t for t in requests if t < head)
    if not lower:
        dist = (upper[-1] - head) if upper else 0
        return upper, dist
    dist = (max_track - head) + max_track + lower[-1]
    return upper + lower, dist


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


def raid5_rebuild_missing(stripe_blocks, failed_idx):
    """利用同条带全部幸存盘块的按位异或重构失效单盘的数据或校验块。"""
    recovered = 0
    for idx, val in enumerate(stripe_blocks):
        if idx != failed_idx:
            recovered ^= val
    return recovered


class SimpleFTL:
    """页级映射闪存转换层教学模型，演示异地更新、贪心垃圾回收、写放大与主机 TRIM。"""

    def __init__(self, num_blocks, pages_per_block):
        self.num_blocks = num_blocks
        self.ppb = pages_per_block
        self.states = [["FREE"] * pages_per_block for _ in range(num_blocks)]
        self.data = [[None] * pages_per_block for _ in range(num_blocks)]
        self.p2l = [[None] * pages_per_block for _ in range(num_blocks)]
        self.erases = [0] * num_blocks
        self.l2p = {}
        self.free_blocks = list(range(1, num_blocks))
        self.cur_blk, self.cur_pg = 0, 0
        self.host_writes = 0
        self.flash_writes = 0
        self.gc_moved = 0

    def _append_phys_page(self, lba, payload):
        """在当前活跃空闲块顺序追加写入一页，写满后切换至下一空闲块。"""
        if self.cur_blk is None:
            self.cur_blk, self.cur_pg = self.free_blocks.pop(0), 0
        b, p = self.cur_blk, self.cur_pg
        self.states[b][p] = "VALID"
        self.data[b][p] = payload
        self.p2l[b][p] = lba
        self.l2p[lba] = (b, p)
        self.flash_writes += 1
        self.cur_pg += 1
        if self.cur_pg == self.ppb:
            self.cur_blk = self.free_blocks.pop(0) if self.free_blocks else None
            self.cur_pg = 0

    def write_lba(self, lba, payload):
        """执行主机逻辑页异地写入，空闲块不足预留阈值时自动触发贪心垃圾回收。"""
        if self.cur_blk is None or len(self.free_blocks) == 0:
            self.collect_garbage()
        if lba in self.l2p:
            old_b, old_p = self.l2p[lba]
            self.states[old_b][old_p] = "INVALID"
        self.host_writes += 1
        self._append_phys_page(lba, payload)

    def trim_lba(self, lba):
        """响应主机 TRIM 通知，立即将目标逻辑页关联的物理页标记为失效以省去无效搬移。"""
        if lba in self.l2p:
            old_b, old_p = self.l2p.pop(lba)
            self.states[old_b][old_p] = "INVALID"

    def waf(self):
        """计算累计写放大系数 WAF（物理闪存总写入页数除以主机逻辑写入页数）。"""
        return round(self.flash_writes / self.host_writes, 4) if self.host_writes else 1.0

    def _select_victim(self):
        """贪心扫描已写满的封闭闪存块，返回残存有效页数量最少的待回收块编号。"""
        closed = [
            b for b in range(self.num_blocks)
            if b != self.cur_blk and b not in self.free_blocks and "FREE" not in self.states[b]
        ]
        return min(closed, key=lambda b: self.states[b].count("VALID"))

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

    def read_lba(self, lba):
        """经页级映射表 L2P 解析物理块页坐标并返回存储载荷。"""
        b, p = self.l2p[lba]
        return self.data[b][p]
