"""编译并测试各阶段的多线程与多核模拟器：python3 test.py

线程部分：每个线程最终的寄存器和它写的内存，必须与这个线程单独在单周期处理器上运行的结果完全相同；
周期数则与能解释的规律比较（访存延迟每增加一个周期，单线程的运行时间恰好增加 lw 的条数，等等）。
多核部分：数据竞争的结果虽然是错的，但在固定的交错方式下每次相同；amoadd 的结果恰好是期望值。
"""
import subprocess, os, sys
from asm import *
os.chdir(os.path.dirname(os.path.abspath(__file__)))

CC = ["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O1"]
subprocess.run([*CC, "-o", "./single", "ref/single.c", "ref/main.c", "-Iref"], check=True)
for n in ("t0", "t1", "t2", "c0", "c1"):
    subprocess.run([*CC, "-o", f"./{n}", f"{n}.c", "main.c"], check=True)

def hexs(prog, tag): return [f"{tag}={i & 0xffffffff:08x}" for i in prog]

def mt(exe, a, b=None, lat=8, delay=0, cycles=3000):
    """运行 exe：a 是第一个线程（核）的程序，b 是第二个；返回 (状态集合, 统计字典)。"""
    args = [f"./{exe}", str(cycles), f"lat={lat}", f"delay={delay}", *hexs(a, "a"), *hexs(b or [], "b")]
    words = subprocess.run(args, capture_output=True, text=True, check=True).stdout.split()
    stat = dict(w.split("=") for w in words if w.startswith(("retired=", "done=")))
    return set(w for w in words if "=" in w and not w.startswith(("retired=", "done="))), \
           {k: int(v) for k, v in stat.items()}

def single(prog, tag=""):
    """程序单独在单周期处理器上运行的结果。寄存器加上线程前缀，内存字不加。"""
    out = subprocess.run(["./single", "3000", *[f"{i & 0xffffffff:08x}" for i in prog]],
                         capture_output=True, text=True, check=True).stdout.split()
    return set((tag + "." if w[0] == "x" else "") + w for w in out if w[0] in "xM")

# ---------------------------------------------------------------------------
# 测试程序。每个线程把一个存储单元反复读出、加上一个数、再写回，共 n 次；最后跳到自己停机。
def counter(addr, n, inc):
    return [addi(1, 0, addr), addi(3, 0, n),
            lw(5, 0, 1), addi(5, 5, inc), sw(5, 0, 1), addi(3, 3, -1), beq(3, 0, 8), jal(0, -20),
            jal(0, 0)]
A, B = counter(512, 10, 3), counter(1024, 7, 5)
# 一个充满相关的程序：连续的数据相关、紧跟 lw 的使用、分支和函数调用式的跳转
HAZ = [addi(1, 0, 5), addi(2, 1, 1), add(3, 1, 2), sub(4, 3, 1), sw(4, 600, 0),
       lw(6, 600, 0), add(7, 6, 6), sw(7, 604, 0), lw(8, 604, 0), beq(8, 7, 8), addi(9, 0, 99),
       jal(1, 8), addi(10, 0, 98), add(11, 1, 8), jal(0, 0)]
HAZ_B = [addi(1, 0, 3), addi(2, 1, 1), add(3, 2, 2), sw(3, 700, 0), lw(4, 700, 0),
         add(5, 4, 4), sw(5, 704, 0), jal(0, 0)]
def want(a, b=None): return single(a, "t0") | (single(b, "t1") if b else set())

ok = True
def report(good, *what):
    global ok
    ok &= bool(good)
    print("PASS" if good else "FAIL", *what)

# ---- t0：单线程，每次 lw 都要等待 lat 个周期 ----------------------------------
for lat in (1, 8, 20):
    st, s = mt("t0", A, lat=lat)
    report(st == want(A) and s["retired"] == 61, "t0 单线程", f"lat={lat}", s)
d1, d2 = mt("t0", A, lat=8)[1]["done"], mt("t0", A, lat=9)[1]["done"]
report(d2 - d1 == 10, "t0 访存延迟每增加一个周期，运行时间增加 lw 的条数 10", d2 - d1)
for p, name in ((HAZ, "HAZ"), (HAZ_B, "HAZ_B")):
    report(mt("t0", p, lat=3)[0] == want(p), "t0", name)

# ---- t1、t2：两个线程，各自的结果与单独运行一致 ------------------------------
res = {}
for exe in ("t1", "t2"):
    for lat in (1, 3, 8, 20):
        for (p, q, name) in ((A, B, "计数器"), (HAZ, HAZ_B, "相关"), (HAZ, A, "混合")):
            st, s = mt(exe, p, q, lat=lat)
            n = mt("t0", p, lat=lat)[1]["retired"] + mt("t0", q, lat=lat)[1]["retired"]
            report(st == want(p, q) and s["retired"] == n, exe, name, f"lat={lat}",
                   "" if st == want(p, q) else f"\n  得到 {sorted(st)}\n  期望 {sorted(want(p, q))}")
            res[exe, lat, name] = s["done"]
# 吞吐量。顺序执行两个程序要的时间是它们单独运行时间之和。
print()
print(f"{'lat':>4}{'顺序':>7}{'t1 细粒度':>11}{'t2 粗粒度':>11}   空闲周期比例（t0 / t1 / t2）")
for lat in (1, 3, 8, 20):
    seq = mt("t0", A, lat=lat)[1]["done"] + mt("t0", B, lat=lat)[1]["done"]
    a0 = mt("t0", A, lat=lat)[1]
    t1, t2 = res["t1", lat, "计数器"], res["t2", lat, "计数器"]
    f = lambda done, r: f"{(done - r) / done:.2f}"
    print(f"{lat:4}{seq:7}{t1:11}{t2:11}   {f(a0['done'], a0['retired'])} / {f(t1, 61 + 43)} / {f(t2, 61 + 43)}")
    if lat >= 8:
        report(t1 < seq and t2 < seq, f"lat={lat} 两种多线程都比顺序执行两个程序快")
# 细粒度多线程的线程之间不争用取指机会，所以两个线程一起运行的时间，等于其中较慢的那个单独运行的时间
for lat in (3, 8, 20):
    both = mt("t1", A, B, lat=lat)[1]["done"]
    alone = max(mt("t1", A, lat=lat)[1]["done"], mt("t1", [jal(0, 0)], B, lat=lat)[1]["done"])
    report(both - alone in (0, 1), "t1 两个线程互不挤占，总时间只比较慢的单独运行多出至多一个周期", lat, both, alone)
# 访存延迟很短时，粗粒度的切换代价不值得；很长时才值得
report(res["t2", 1, "计数器"] > mt("t0", A, lat=1)[1]["done"] + mt("t0", B, lat=1)[1]["done"], "t2 lat=1 时切换得不偿失")

# ---- 多核 -----------------------------------------------------------------------
# 不共享数据时，共享内存的两个核与各自单独运行的结果相同
for exe in ("c0", "c1"):
    st, s = mt(exe, A, B)
    report(st == want(A, B), exe, "两个核各用各的计数器")
# 共享同一个计数器：每个核加 10 次，期望是 20
N = 10
P = counter(512, N, 1)
print()
print("数据竞争：两个核各对同一个计数器加 10 次，核 1 比核 0 晚 delay 个周期开始，lat=8")
expect_race = {0: 10, 3: 10, 12: 11, 50: 13, 100: 15, 200: 20}
for delay, v in expect_race.items():
    got = sorted(mt("c0", P, P, delay=delay)[0])
    again = sorted(mt("c0", P, P, delay=delay)[0])
    final = next(int(w.split("=")[1]) for w in got if w.startswith("M[512]"))
    print(f"  delay={delay:3} 计数器={final}")
    report(final == v and got == again and final <= 2 * N, "c0 数据竞争", f"delay={delay}")
# amoadd：每次增加 1，两个核各 10 次，结果恰好是 20，与节奏无关
AMO = [addi(1, 0, 512), addi(2, 0, 1), addi(3, 0, N),
       amoadd(5, 2, 1), addi(3, 3, -1), beq(3, 0, 8), jal(0, -12), jal(0, 0)]
for delay in (0, 3, 12, 50, 200):
    st, s = mt("c1", AMO, AMO, delay=delay)
    report("M[512]=20" in st, "c1 amoadd", f"delay={delay}")
# amoadd 的单条语义：rd 得到旧值，内存得到旧值加 rs2；rs2 紧挨着前一条指令产生，也要拿到前递的值
ONE = [addi(1, 0, 512), addi(2, 0, 7), sw(2, 0, 1), addi(4, 0, 3), amoadd(5, 4, 1), add(6, 5, 5), jal(0, 0)]
st, _ = mt("c1", ONE)
report(st == {"t0.x1=512", "t0.x2=7", "t0.x4=3", "t0.x5=7", "t0.x6=14", "M[512]=10"}, "c1 单条 amoadd 的语义", sorted(st))

print("\nPASS 全部通过" if ok else "\nFAIL 有测试失败")

# 正文和幻灯片里的每一段代码，必须逐字出现在某个代码文件中
import re, glob
def strip(s):                      # 幻灯片上的代码可以去掉行尾注释
    return re.sub(r"(\S)[ \t]+(//|#).*$", r"\1", s, flags=re.M)
srcs = {"c": [open(f).read() for f in glob.glob("*.c") + glob.glob("*.h")],
        "python": [open(f).read() for f in glob.glob("*.py")]}
for k in srcs: srcs[k] += [strip(s) for s in srcs[k]]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md): continue
    for lang, blk in re.findall(r"```(c|python)\n(.*?)\n```", open(md).read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs[lang]):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
