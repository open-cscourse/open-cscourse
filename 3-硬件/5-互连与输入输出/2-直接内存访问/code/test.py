"""验证 3.5.2 直接内存访问配套代码与正文一致性 python3 test.py"""
import glob
import os
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import dma_engine as de

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. PIO 与 DMA 吞吐及处理器核占用率对比（4 KiB 与 1 MiB 数据块）
res_4k = de.compare_pio_vs_dma(4096)
res_1m = de.compare_pio_vs_dma(1048576)
report(
    "pio_vs_dma_scaling",
    res_4k["pio_wall_ns"] == 128000.0
    and res_1m["pio_wall_ns"] == 32768000.0
    and res_1m["wall_speedup"] > 210.0
    and res_1m["cpu_saved_ratio"] > 0.9999,
    f"4K_pio={res_4k['pio_wall_ns']}ns 1M_speedup={res_1m['wall_speedup']}x saved={res_1m['cpu_saved_ratio']}",
)

# 2. 分散聚集（SGL）跨离散物理页聚合与 SQ/CQ 双环相位翻转回绕验证
dram_buf = bytearray(512)
dram_buf[32:48] = b"HEADER_16B_BLOCK"
dram_buf[160:176] = b"PAYLOAD_PART_ONE"
dram_buf[320:336] = b"PAYLOAD_PART_TWO"
ring = de.SqCqDmaRing(dram_buf, ring_size=4)
# 第一批提交 3 笔请求（含 1 笔 3 段分散聚集传输），仅敲 1 次门铃
ring.stage_sgl(
    req_id=101,
    sgl=[(32, 400, 16), (160, 416, 16), (320, 432, 16)],
)
ring.stage_sgl(req_id=102, sgl=[(32, 448, 8)])
ring.stage_sgl(req_id=103, sgl=[(160, 456, 8)])
ring.ring_doorbell_and_run()
batch1 = ring.poll_completions()
# 第二批再提交 3 笔请求，触发容量为 4 的 CQ 越过 0 号槽回绕并自动翻转 Phase Bit
ring.stage_sgl(req_id=104, sgl=[(320, 464, 8)])
ring.stage_sgl(req_id=105, sgl=[(32, 472, 8)])
ring.stage_sgl(req_id=106, sgl=[(160, 480, 8)])
ring.ring_doorbell_and_run()
batch2 = ring.poll_completions()
assembled = bytes(dram_buf[400:448])
report(
    "scatter_gather_and_cq_phase_wrap",
    assembled == b"HEADER_16B_BLOCKPAYLOAD_PART_ONEPAYLOAD_PART_TWO"
    and batch1 == [(101, 48), (102, 8), (103, 8)]
    and batch2 == [(104, 8), (105, 8), (106, 8)]
    and ring.cpu_phase == 0,
    f"batch1={batch1} batch2={batch2} cpu_phase_after_wrap={ring.cpu_phase}",
)

# 3. 非一致性缓存双向陈旧数据隐患与显式 Clean / Invalidate 修复
sim = de.NonCoherentCacheSim(mem_bytes=512, line_bytes=64)
sim.dram[64:76] = b"OLD_DRAM_DAT"
# 发送方向隐患 CPU 写缓存未刷回，外设 DMA 读到旧主存数据
sim.cpu_write(64, b"NEW_TX_FRAME")
stale_tx = sim.dma_tx_read_dram(64, 12)
sim.clean_range(64, 12)
clean_tx = sim.dma_tx_read_dram(64, 12)
# 接收方向隐患 CPU 缓存已驻留旧副本，外设 DMA 写主存后 CPU 仍命中旧缓存
_ = sim.cpu_read(192, 12)  # 预热驻留全零旧缓存行
sim.dma_rx_write_dram(192, b"FRESH_RX_PKT")
stale_rx = sim.cpu_read(192, 12)
sim.invalidate_range(192, 12)
fresh_rx = sim.cpu_read(192, 12)
report(
    "non_coherent_cache_hazards_and_sync",
    stale_tx == b"OLD_DRAM_DAT"
    and clean_tx == b"NEW_TX_FRAME"
    and stale_rx == bytes(12)
    and fresh_rx == b"FRESH_RX_PKT",
    f"stale_tx={stale_tx} clean_tx={clean_tx} fresh_rx={fresh_rx}",
)

# 4. IOMMU 连续 IOVA 映射离散物理页帧及跨设备/越权 DMA 攻击拦截
iommu = de.SimpleIommu(page_bytes=4096)
iommu.map_page("nic0", 0x10000, 0x9000, perm="R")
iommu.map_page("nic0", 0x11000, 0x2000, perm="RW")
pa0 = iommu.translate("nic0", 0x10180, access="R")
pa1 = iommu.translate("nic0", 0x11040, access="W")
blocked_ro = False
blocked_unmapped = False
blocked_other_dev = False
try:
    iommu.translate("nic0", 0x10180, access="W")
except PermissionError:
    blocked_ro = True
try:
    iommu.translate("nic0", 0x00000, access="R")  # 企图越界读取内核低地址页
except PermissionError:
    blocked_unmapped = True
try:
    iommu.translate("evil_usb", 0x11040, access="R")  # 另一外设冒用 nic0 的 IOVA
except PermissionError:
    blocked_other_dev = True
report(
    "iommu_translation_and_isolation",
    pa0 == 0x9180
    and pa1 == 0x2040
    and blocked_ro
    and blocked_unmapped
    and blocked_other_dev,
    f"pa0={hex(pa0)} pa1={hex(pa1)} ro={blocked_ro} unmap={blocked_unmapped} dev={blocked_other_dev}",
)

# 5. AXI4 4 KiB 边界突发切分与二维步长（2D Stride）张量分块搬运
# 起始于 0x0FC0（距 4 KiB 边界仅剩 64 B），传输 384 B，最大单次突发 256 B
bursts = de.split_axi_bursts(0x0FC0, 384, beat_bytes=16, max_beats=16, boundary=4096)
# 从 8x8 字节矩阵（行步长 8）切出左上偏移 (row=1, col=2) 的 3x4 子分块紧凑装入片上 SRAM（步长 4）
mat = bytearray(i for i in range(64))
spad = bytearray(12)
moved_2d = de.dma_copy_2d_stride(
    mat, spad, src_base=1 * 8 + 2, dst_base=0, x_bytes=4, y_rows=3, src_stride=8, dst_stride=4
)
expected_tile = bytes([10, 11, 12, 13, 18, 19, 20, 21, 26, 27, 28, 29])
report(
    "axi_4k_split_and_2d_stride_tile",
    bursts == [(0x0FC0, 64), (0x1000, 256), (0x1100, 64)]
    and moved_2d == 12
    and bytes(spad) == expected_tile,
    f"bursts={[(hex(a), n) for a, n in bursts]} tile={list(spad)}",
)

# 6. 正文和幻灯片中的多行 Python 代码必须逐字出现在 code/*.py 中
srcs = [open(f, encoding="utf-8").read() for f in glob.glob("*.py")]
srcs += [re.sub(r"(\S)[ \t]+#.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md):
        continue
    for blk in re.findall(r"```python\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            report("verbatim_" + os.path.basename(md), False, blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
