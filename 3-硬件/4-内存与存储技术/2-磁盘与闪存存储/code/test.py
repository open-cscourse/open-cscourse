"""验证 3.4.2 磁盘与闪存存储配套代码与正文一致性：python3 test.py"""
import glob
import os
import random
import re
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, ".")

import storage_sim as ss

ok = True


def report(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


# 1. 机械硬盘三段延迟模型：7200 RPM 盘随机 4 KiB 仅约 78.82 IOPS (0.3079 MiB/s)，顺序 64 MiB 达 192.3846 MiB/s
lat_4k, iops_4k, bw_4k = ss.hdd_io_metrics(4096)
lat_64m, iops_64m, bw_64m = ss.hdd_io_metrics(64 * 1024 * 1024)
bw_ratio = round(bw_64m / bw_4k, 1)
report(
    "hdd_random_vs_sequential_gap",
    abs(lat_4k - 12.6862) < 1e-3
    and 78.0 < iops_4k < 80.0
    and bw_64m > 192.0
    and bw_ratio > 620.0,
    f"4K={lat_4k}ms/{iops_4k}IOPS/{bw_4k}MiB/s 64M={bw_64m}MiB/s gap={bw_ratio}x",
)

# 2. C-SCAN 单向循环磁道调度：消除随机往返摆臂并按单向递增次序服务
reqs = [180, 30, 115, 10, 150]
order, cscan_dist = ss.cscan_schedule(50, reqs, max_track=199)
fcfs_dist = sum(abs(a - b) for a, b in zip([50] + reqs[:-1], reqs))
report(
    "cscan_elevator_schedule",
    order == [115, 150, 180, 10, 30] and cscan_dist == 378 and cscan_dist < fcfs_dist,
    f"order={order} cscan_dist={cscan_dist} < fcfs_dist={fcfs_dist}",
)

# 3. RAID 5 小写惩罚（1 次逻辑写 -> 2 读 + 2 写共 4 次物理 I/O）与任意单盘异或重建
d0, d1, d2 = 0x1234, 0x5678, 0x9ABC
p0 = d0 ^ d1 ^ d2
stripe0 = [d0, d1, d2, p0]
stripe1, r_cnt, w_cnt = ss.raid5_small_write(stripe0, data_idx=0, parity_idx=3, new_val=0xCAFE)
rebuilt_d0 = ss.raid5_rebuild_missing(stripe1, failed_idx=0)
rebuilt_d2 = ss.raid5_rebuild_missing(stripe1, failed_idx=2)
report(
    "raid5_rmw_and_rebuild",
    r_cnt == 2
    and w_cnt == 2
    and stripe1[3] == (0xCAFE ^ d1 ^ d2)
    and rebuilt_d0 == 0xCAFE
    and rebuilt_d2 == d2,
    f"reads={r_cnt} writes={w_cnt} rebuilt_d0={hex(rebuilt_d0)}",
)

# 4. 页级 FTL 异地更新与贪心垃圾回收数据完整性及写放大 WAF > 1 验证
rng1 = random.Random(42)
ftl_no_trim = ss.SimpleFTL(num_blocks=8, pages_per_block=4)  # 物理 32 页
expected = {}
for lba in range(24):
    expected[lba] = f"v0_{lba}"
    ftl_no_trim.write_lba(lba, expected[lba])
# 模拟文件系统已删除 LBA 14..23，但未下发 TRIM，随后对活跃块 LBA 0..13 随机覆写 96 次
for step in range(96):
    hot_lba = rng1.randint(0, 13)
    expected[hot_lba] = f"u{step}_{hot_lba}"
    ftl_no_trim.write_lba(hot_lba, expected[hot_lba])
integrity_ok = all(ftl_no_trim.read_lba(k) == expected[k] for k in range(14))
waf_no_trim = ftl_no_trim.waf()
report(
    "ftl_out_of_place_and_gc",
    integrity_ok and waf_no_trim > 1.5 and sum(ftl_no_trim.erases) > 0,
    f"waf_no_trim={waf_no_trim} gc_moved={ftl_no_trim.gc_moved} erases={sum(ftl_no_trim.erases)}",
)

# 5. 主机 TRIM 协同降低写放大：相同工作负载下对已删文件块 LBA 14..23 提前下发 TRIM，显著减少 GC 搬移与 WAF
rng2 = random.Random(42)
ftl_with_trim = ss.SimpleFTL(num_blocks=8, pages_per_block=4)
for lba in range(24):
    ftl_with_trim.write_lba(lba, f"v0_{lba}")
for dead_lba in range(14, 24):
    ftl_with_trim.trim_lba(dead_lba)
for step in range(96):
    hot_lba = rng2.randint(0, 13)
    ftl_with_trim.write_lba(hot_lba, f"u{step}_{hot_lba}")
waf_with_trim = ftl_with_trim.waf()
report(
    "ftl_trim_reduces_waf",
    waf_with_trim < waf_no_trim and ftl_with_trim.gc_moved < ftl_no_trim.gc_moved,
    f"waf_trim={waf_with_trim} < waf_no_trim={waf_no_trim} (moved {ftl_with_trim.gc_moved} vs {ftl_no_trim.gc_moved})",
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
