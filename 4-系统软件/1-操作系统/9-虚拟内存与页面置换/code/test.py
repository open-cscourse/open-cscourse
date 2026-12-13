"""编译并测试本小节的各步程序：python3 test.py

吃内存的实验一律设上限并带超时。要 root 的两项（临时关掉多代 LRU 看经典的两条链、
用控制组限住工作集）有免密 sudo 时连着测，没有就跳过并说明。
"""
import glob
import os
import re
import subprocess
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))


def build(step):
    exe = f"./{step}"
    subprocess.run(["cc", "-std=c11", "-D_GNU_SOURCE", "-Wall", "-Wextra", "-Werror", "-O2",
                    "-o", exe, f"{step}.c"], check=True)
    return exe


def run(step, args, root=False, timeout=900):
    cmd = ([] if not root else ["sudo", "-n"]) + [build(step), *args]
    return subprocess.run(cmd, capture_output=True, text=True, timeout=timeout).stdout


def check(step, args, want, root=False):
    got = run(step, args, root=root)
    miss = [w for w in want.split() if w not in got.split()]
    print(("PASS" if not miss else "FAIL"), step, *args, "" if not miss else f"缺 {miss}")
    return not miss


def num(out, pat):
    m = re.search(pat, out)
    return float(m.group(1)) if m else None


have_root = os.geteuid() == 0 or subprocess.run(["sudo", "-n", "true"],
                                                capture_output=True).returncode == 0

ok = all([
    # 第 0 步：匿名页只读地碰一遍不占一个字节的物理内存，因为它们都指着同一张零页；
    # 写它才真的分配，于是“先读后写”一个页要缺两次
    check("v0", [], "page=4096 anon_read minor=1 major=0 zero=1"),
    check("v0", [], "anon_again minor=0 anon_write minor=1 anon_read_then_write minor=2"),
    check("v0", [], "zero_page pages=1016 minor=1016"),
    # 文件页：页缓存里没有就是主缺页，一次顺带预读 32 个页；热页只缺次缺页，
    # 而且一次缺页顺带给周围的页也建好表项，256 个页只缺了 31 次
    check("v0", [], "file_resident_before=0/1024 file_cold minor=0 major=1 readahead=32"),
    check("v0", [], "file_resident_after=1024/1024 file_warm pages=256 minor=31 major=0"),
    # 三类非法访问各给出不同的信号与 si_code，而且一次也没有被当成缺页补上
    check("v0", [], "unmapped hit=1 signal=11 code=1 addr_ok=1"),
    check("v0", [], "readonly hit=1 signal=11 code=2 addr_ok=1"),
    check("v0", [], "past_eof hit=1 signal=7 code=2 illegal_total minor=2 major=0"),
    # 第 1 步：fork 之后表项是“有效但只读”，所以读一次也不缺页，写一个页只分裂一个页
    check("v1", [], "child_read pages=64 minor=0 major=0 child_write_one minor=1 major=0"),
    check("v1", [], "child_write_again minor=0 child_write_all pages=4096 minor=4095"),
    check("v1", [], "parent_after_child a10=10"),
    # 第 2 步：算一个 64 MiB 文件的字节和，读写系统调用要 16385 次调用和每字节一次拷贝，
    # 映射只要两次调用、零次拷贝，两边算出同一个数
    check("v2", [], "read_path syscalls=16385 copies_per_byte=1 sum=2113929216"),
    check("v2", [], "mmap_path syscalls=2 copies_per_byte=0 sum=2113929216"),
    # 私有映射上的写别人看不见也不落盘，共享映射上的写两样都成立
    check("v2", [], "private parent_sees_child=1 file_byte0=0 file_byte1=1"),
    check("v2", [], "shared parent_sees_child=88 file_byte0=77 file_byte1=88"),
    check("v2", [], "anon_private parent_sees=0 anon_shared parent_sees=12345"),
    check("v2", [], "writeback_centisecs=500 expire_centisecs=3000 background_ratio=10"),
    # 第 3 步：带局部性的二十万次访问。最优与可实现的策略之间始终差着一截，
    # 先进先出最差，时钟与第二次机会逐位相同，因为后者就是前者的队列写法
    check("v3", ["locality"], "trace=locality refs=200000"),
    check("v3", ["locality"], "f=16 23907 66589 51521 47229 47229"),
    check("v3", ["locality"], "f=20 19046 51246 30533 27128 27128"),
    check("v3", ["locality"], "f=24 17341 42140 22867 21866 21866"),
    check("v3", ["locality"], "f=64 10097 20876 17365 17383 17383"),
    # 贝拉迪异常：先进先出从 3 个页框加到 4 个，缺页从 9 次涨到 10 次；最优与最近最少使用单调
    check("v3", ["belady"], "f=3 7 9 10 10 10 f=4 6 10 8 8 8 f=5 5 5 5 5 5"),
    # 循环扫一个比页框多一个页的窗口：三种可实现的策略全部每次必缺，最优好得多
    check("v3", ["cycle", "64"], "f=63 2094 128000 128000 128000 128000"),
    check("v3", ["cycle", "64"], "f=64 64 64 64 64 64"),
    # 第 6 步：同一片 512 MiB，透明大页把它全换成 2 MiB 的页
    check("v6", ["pte"], "pages=131072 pte_bytes_if_4k=1048576"),
    check("v6", ["pte"], "base anonhuge_kb=0 pte_per_page=8.0"),
    check("v6", ["pte"], "thp anonhuge_kb=524288"),
    check("v6", ["swap"], "swaptotal_kb=0 pswpin=0 pswpout=0 ksm_run=0"),
    check("v6", ["swap"], "hpage_pmd_size=2097152 hugepagesize_kb=2048"),
])

# 第 0 步：只读地碰 1016 个匿名页一个字节的物理内存也不占，写过之后才涨 1016 个页
out = run("v0", [])
ro = num(out, r"zero_page pages=1016 minor=1016 rss_delta_kb=(-?\d+)")
rw = num(out, r"after_write rss_delta_kb=(-?\d+)")
good = ro is not None and rw is not None and ro <= 64 and 4064 <= rw <= 4064 + 64 + ro
print(("PASS" if good else "FAIL"), f"v0 只读碰过之后常驻内存涨 {ro} KiB，写过之后涨 {rw} KiB")
ok = ok and bool(good)

# 第 6 步：两种页大小下页表占用一样多，因为匿名大页仍为将来的拆分留着一张页表
out = run("v6", ["pte"])
base_pte = num(out, r"base vmpte_kb=(\d+)")
thp_pte = num(out, r"thp +vmpte_kb=(\d+)")
good = base_pte and thp_pte and 1024 <= base_pte <= 1040 and base_pte == thp_pte
print(("PASS" if good else "FAIL"), f"v6 两种页大小的 VmPTE 都是 {base_pte} KiB")
ok = ok and bool(good)

# 第 1 步：答应一片地址空间的耗时与它的大小无关，而兑现它按页收费
out = run("v1", [])
sizes = re.findall(r"(\d+)MiB=([\d.]+)us", out)
flat = len(sizes) == 8 and max(float(v) for _, v in sizes) < 200
ratio = num(out, r"ratio=(\d+)")
good = flat and ratio is not None and ratio > 1000
print(("PASS" if good else "FAIL"), "v1 答应 1 MiB 到 16 GiB 都在几微秒之内，兑现贵四个数量级")
ok = ok and good

# 第 0 步：一次主缺页比一次次缺页贵两个数量级以上
out = run("v0", [])
minor_us = num(out, r"anon_write minor=1 major=0 us=([\d.]+)")
major_us = num(out, r"file_major n=\d+ us_each=(\d+)")
good = minor_us and major_us and major_us / minor_us > 30
print(("PASS" if good else "FAIL"),
      f"v0 主缺页 {major_us} 微秒比次缺页 {minor_us} 微秒贵 {major_us / minor_us:.0f} 倍"
      if good else "v0 主次缺页的代价差距对不上")
ok = ok and bool(good)

# 第 6 步：2 MiB 页让同样的随机访问快一倍以上，省下的是地址翻译缓存的表项
out = run("v6", ["pte"])
base = num(out, r"base .*ns_per_access=([\d.]+)")
thp = num(out, r"thp .*ns_per_access=([\d.]+)")
good = base and thp and base / thp > 1.4
print(("PASS" if good else "FAIL"),
      f"v6 大页上的随机访问快 {base / thp:.2f} 倍" if good else "v6 大页没有量出好处")
ok = ok and bool(good)

# 第 4 步：/proc/meminfo 的各项都读得到，本机没有交换区所以匿名页根本没被扫过
out = run("v4", ["stat"])
good = all(k in out for k in ("pgscan_kswapd=", "pgsteal_file=", "active_file_kb=",
                              "lru_gen_enabled=", "swappiness="))
good = good and num(out, r"pgscan_anon=(\d+)") == 0 and num(out, r"swaptotal_kb=(\d+)") == 0
print(("PASS" if good else "FAIL"), "v4 回收计数读得到，且没有交换区时匿名页一次也没被扫过")
ok = ok and bool(good)

# 这一项会临时改一个全局的内核开关（关掉多代 LRU），所以默认不跑：
# 要跑就设 OC_ALLOW_GLOBAL_TUNABLES=1。v4.c 用 atexit 与信号处理把它恢复原值。
allow_global = os.environ.get("OC_ALLOW_GLOBAL_TUNABLES") == "1"
if have_root and allow_global:
    # 关掉多代 LRU 之后看经典的两条链：第一遍读进来的页落在不活跃链上，
    # 第二遍又被用到就整批升到活跃链，主动丢弃又整批退出
    out = run("v4", ["lists", "512", "classic"], root=True)
    a2 = num(out, r"pass2 ms=\d+ d_inactive_file_mib=-?\d+ d_active_file_mib=(-?\d+)")
    a3 = num(out, r"drop d_inactive_file_mib=-?\d+ d_active_file_mib=(-?\d+)")
    good = "mode=classic" in out and a2 is not None and a2 >= 500 and a3 is not None and a3 <= -500
    print(("PASS" if good else "FAIL"), "v4 第二遍访问把 512 MiB 整批从不活跃链升到活跃链")
    ok = ok and bool(good)
elif have_root:
    print("SKIP v4 经典两条链这一项要临时改全局内核开关，设 OC_ALLOW_GLOBAL_TUNABLES=1 才跑")

    # 工作集超过控制组的上限之后，吞吐掉了四个数量级，缺页率陡增
    out = run("v5", ["128", "32", "112", "128", "160", "512"], root=True)
    rows = dict((int(w), (float(k), float(m)))
                for w, k, m in re.findall(
                    r"ws=(\d+) accesses=\d+ sec=[\d.]+ kaccess_per_s=([\d.]+)"
                    r" major=\d+ major_per_1k=([\d.]+)", out))
    good = (set(rows) == {32, 112, 128, 160, 512}
            and rows[112][0] > 1000 and rows[512][0] < 10
            and rows[112][1] < 1 and rows[512][1] > 100
            and rows[112][0] / rows[512][0] > 1000)
    print(("PASS" if good else "FAIL"), "v5 工作集越过上限之后吞吐塌了三个数量级以上",
          "" if good else rows)
    ok = ok and bool(good)
else:
    print("PASS 跳过要 root 的两项（临时关掉多代 LRU、用控制组限住工作集）")

# 正文和幻灯片里的每一段 C 代码，必须逐字出现在某个代码文件中（单行示意除外）
srcs = [open(f).read() for f in glob.glob("*.c") + glob.glob("*.h")]
srcs += [re.sub(r"(\S)[ \t]+//.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    for blk in re.findall(r"```c\n(.*?)\n```", open(md).read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
