"""编译并测试本小节的各步程序：python3 test.py

凡是要吃内存的实验都带上限和超时。/proc/slabinfo 与控制组只有 root 读得写得，
有免密 sudo 时连这两项一起测，没有就跳过它们并说明。
"""
import glob
import os
import re
import subprocess
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
LIBS = {"m2": ["-lpthread", "-lm"]}


def build(step):
    exe = f"./{step}"
    subprocess.run(["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O2", "-o", exe,
                    f"{step}.c", *LIBS.get(step, [])], check=True)
    return exe


def run(step, args, root=False, timeout=600):
    cmd = ([] if not root else ["sudo", "-n"]) + [build(step), *args]
    return subprocess.run(cmd, capture_output=True, text=True, timeout=timeout).stdout


def check(step, args, want, root=False):
    got = run(step, args, root=root)
    miss = [w for w in want.split() if w not in got.split()]
    print(("PASS" if not miss else "FAIL"), step, *args, "" if not miss else f"缺 {miss}")
    return not miss


def check_in(step, args, pieces, root=False):
    got = run(step, args, root=root)
    miss = [w for w in pieces if w not in got]
    print(("PASS" if not miss else "FAIL"), step, *args, "" if not miss else f"缺 {miss}")
    return not miss


have_root = os.geteuid() == 0 or subprocess.run(["sudo", "-n", "true"],
                                                capture_output=True).returncode == 0

ok = all([
    # 第 0 步：必须连续地装入时，首次适配平均只用到 78.6% 的内存，78% 的时刻明明总空闲够
    # 却没有一块够；空洞数与在用块数之比落在 Knuth 的二分之一规则上
    check("m0", ["f"], "placed=827 blocked=2000 extfrag=1566 holes=4.37 live=8.35 ratio=0.52"
                       " util=0.786 maxfree=0.416 move=931840"),
    check("m0", ["b"], "placed=847 extfrag=1463 holes=4.16 ratio=0.49 util=0.805 move=868352"),
    check("m0", ["w"], "placed=798 extfrag=1701 holes=4.21 ratio=0.52 util=0.763 move=589824"),
    # 一出现外部碎片就紧凑化：利用率升到 93.8%，代价是搬了 250493952 个字节
    check("m0", ["f", "1"], "placed=989 extfrag=334 holes=1.81 util=0.938 move=250493952"
                            " compactions=334"),
    # 第 1 步：分段的地址翻译。七次访问里四次合法、三次被硬件挡住，
    # 换一套基址同一个逻辑地址落到别处，而代码段两个进程共用一份
    check("m1", ["t"], "faults=3 relocated=yes shared_text=yes"),
    # 同一条任务流：整块装入与第 0 步的首次适配逐个相同，分段好一些，定长页把外部碎片清零
    check("m1", ["o"], "placed=827 starve=1566 holes=4.37 util=0.786 internal=0.000"),
    check("m1", ["s"], "placed=868 starve=1353 holes=12.90 util=0.833 internal=0.000"),
    check("m1", ["p"], "placed=969 starve=0 holes=3.29 util=0.937 internal=0.015 peak=1.000"),
    # 第 2 步：本机一个进程的地址空间。各段都认得出来，线程栈下面有一页没有权限的保护页
    check_in("m2", ["maps"], ["本程序的代码", "本程序的可写数据与 bss", "[heap]", "[stack]",
                              "[vdso]", "[vvar]", "共享库的代码", "guardsize=4K",
                              "它下面一段是 ---p", "rlimit=8192K"]),
    # 地址空间布局随机化的位数：映射区与程序 28 位、栈 22 位、堆相对程序基址再随机 18 位
    check("m2", ["aslr", "200"], "exe=28 heap=28 mmap=28 stack=22 vdso=28 heap_rel=18"),
    check("m2", ["norand", "5"], "exe=0 heap=0 mmap=0 stack=0 vdso=0 heap_rel=0"),
    # 第 3 步：brk 一次推 132 KiB，glibc 在 131049 字节这个请求上从堆改走 mmap
    check("m3", ["brk"], "brk_steps=3 first_step=132K"),
    check("m3", ["thr"], "threshold=131049 default=131072 first=mmap second=heap double=mmap"),
    check("m3", ["file"], "shared_anon=0K anon_anon=64K private_write_visible=no"),
    # 要到的不等于用上的：256 MiB 映射进来常驻内存一点不涨，碰过的页才涨
    check("m3", ["touch", "256", "n"], "vgrow=262144K rss_reserve=0K rss_sparse=512K"
                                       " rss_full=262144K faults=65536"),
    check("m3", ["touch", "256", "h"], "vgrow=262144K rss_reserve=0K rss_sparse=262144K"
                                       " faults=128"),
    # 第 4 步：用户那一半正好 128 TiB，越过上界、非正规地址、内核地址都读不动
    check("m4", [], "top=0x7ffffffff000 user_tib=128 la57=0（五级页表）smep=1 smap=1 pti=1"),
    check_in("m4", [], ["si_code=128，si_addr=0", "si_addr=0xffff888000000000"]),
    # 第 5 步：伙伴系统 0 到 10 共 11 阶，各阶空闲块的字节数合起来正好是 MemFree
    check("m5", ["buddy"], "orders=11 maxorder=10"),
    check("m5", ["press", "256"], "press=256MiB"),
    # 第 6 步：过量提交。申请四倍于物理内存仍然成功，Committed_AS 照记，常驻内存不涨
    check("m6", ["commit", "4"], "commit_formula=ok noreserve_delta_gib=0"),
    check("m6", ["rlimit", "256"], "rlimit cap=256MiB errno=12"),
])

# 伙伴系统的空闲总量与 MemFree 的差额、按阶分布都随系统状态变，只核对不变式
out = run("m5", ["buddy"])
m = re.search(r"buddy_free=(\d+)K memfree=(\d+)K", out)
same = m and abs(int(m.group(1)) - int(m.group(2))) <= int(m.group(2)) // 50
print(("PASS" if same else "FAIL"), "m5 buddy 各阶空闲块合计与 MemFree 相差不到 2%")
ok = ok and bool(same)

out = run("m6", ["commit", "4"])
m = re.search(r"reserve_gib=(\d+) rss_delta=\d+K commit_delta_gib=(\d+)", out)
same = m and m.group(1) == m.group(2)
print(("PASS" if same else "FAIL"), "m6 Committed_AS 涨的正是申请下来的那么多")
ok = ok and bool(same)

if have_root:
    # 只有 root 读得了 /proc/slabinfo：每片装得下的对象数乘对象大小不超过这片的字节数
    ok = check("m5", ["slab"], "bad=0", root=True) and ok
    ok = check_in("m5", ["slab"], ["kmalloc-96(96B,42/片)", "kmalloc-8(8B,512/片)"],
                  root=True) and ok
    # 内核代码落在 0xffffffff80000000 往上那一吉字节里，按 2 MiB 对齐
    ok = check("m4", [], "aligned_2mib=1", root=True) and ok
    # 控制组里把内存真的写满：只有那个子进程挨了 9 号信号，机器本身不受影响
    ok = check("m6", ["oom", "64"], "oom moved=1 signal=9 oom_kill=1 cap=64MiB", root=True) and ok
else:
    print("PASS 跳过要 root 的三项（/proc/slabinfo、kallsyms 的符号地址、控制组的内存上限）")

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
