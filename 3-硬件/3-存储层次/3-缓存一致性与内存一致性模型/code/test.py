"""编译并测试各阶段的多核缓存模拟器：python3 test.py
falseshare.c 和 sb.c 是在真实机器上运行的程序，结果与机器有关，所以这里只检查它们能编译、
数据文件 falseshare.csv 和 sb.csv 的格式正确并且与正文引用的结论相符，不重新运行它们。"""
import subprocess, os, sys, random, re, glob
os.chdir(os.path.dirname(os.path.abspath(__file__)))

CC = ["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O1"]
def build(out, src, cores=None, extra=()):
    d = [f"-DCORES={cores}"] if cores else []
    subprocess.run(CC + d + ["-o", out, src, *extra], check=True)

for s in range(4): build(f"m{s}", f"m{s}.c", extra=["main.c"])
for s in (1, 2): build(f"m{s}_4", f"m{s}.c", 4, ["main.c"])           # 4 个核，用来做随机测试
build("m2_8", "m2.c", 8, ["main.c"])                                  # 8 个核，与目录协议比较
build("m3_8", "m3.c", 8, ["main.c"])
build("m3_4", "m3.c", 4, ["main.c"])
build("m4", "m4.c"); build("m5", "m5.c")
for p in ("falseshare", "sb"):
    subprocess.run(CC[:5] + ["-O2", "-pthread", "-o", p, f"{p}.c"], check=True)

def run(prog, trace):
    out = subprocess.run([f"./{prog}"], input=trace, capture_output=True, text=True, check=True).stdout.split()
    return {k: float(v) for k, v in (kv.split("=") for kv in out)}

ok = True
def check(name, cond, info=""):
    global ok
    print("PASS" if cond else "FAIL", name, "" if cond else info)
    ok &= bool(cond)

def lines(ops):                       # [(核, R 或 W, 地址[, 值])] 变成 main.c 读取的文本
    return "".join(f"{o[0]} {o[1]} {o[2]:#x}" + (f" {o[3]}" if len(o) > 3 else "") + "\n" for o in ops)

# ---- 第 0 步：没有一致性协议，一个核读到了过时的值 ----
bad = lines([(0, "R", 0x40), (1, "W", 0x40, 7), (0, "R", 0x40), (1, "R", 0x40)])
r = run("m0", bad)
check("m0 核 0 第二次读到过时的值", r["stale"] == 1 and r["loads"] == 3, r)
out = subprocess.run(["./m0", "-v"], input=bad, capture_output=True, text=True).stdout
check("m0 核 1 读自己写的值，核 0 读到旧值", "核 0 读 0x40 得到 0，但最新写入的值是 7" in out and "核 1 读 0x40 得到 7" in out, out)
# 第二种症状：两个核都写同一个字，各自的缓存里是不同的值
two = lines([(0, "W", 0x40, 1), (1, "W", 0x40, 2), (0, "R", 0x40), (1, "R", 0x40)])
check("m0 两个核各自看到自己写的值", run("m0", two)["stale"] == 1)

# ---- 第 1 至 3 步：同样的序列不再读到过时的值 ----
for p in ("m1", "m2", "m3"):
    r = run(p, bad)
    check(f"{p} 同一个序列读到最新的值", r["stale"] == 0 and r["loads"] == 3, r)
    check(f"{p} 两个核交替写同一个字不出错", run(p, two)["stale"] == 0)

# ---- MSI 的状态转移：逐格检查总线事务 ----
def msi(prog, ops, **want):
    r = run(prog, lines(ops))
    got = {k: r[k] for k in want}
    check(f"{prog} {ops}", got == {k: float(v) for k, v in want.items()}, r)
    return r
R, W = "R", "W"
msi("m1", [(0, R, 0)], bus_rd=1, bus_rdx=0, bus_upgr=0)                       # I 本地读：BusRd
msi("m1", [(0, R, 0), (0, R, 0)], bus_rd=1, hits=1)                           # S 本地读：命中
msi("m1", [(0, R, 0), (0, W, 0, 1)], bus_rd=1, bus_rdx=0, bus_upgr=1)         # S 本地写：BusUpgr
msi("m1", [(0, W, 0, 1)], bus_rd=0, bus_rdx=1, bus_upgr=0)                    # I 本地写：BusRdX
msi("m1", [(0, W, 0, 1), (0, R, 0), (0, W, 0, 2)], bus_rdx=1, bus_rd=0, bus_upgr=0, hits=2)   # M 本地读写：命中
msi("m1", [(0, W, 0, 1), (1, R, 0)], bus_rdx=1, bus_rd=1, flushes=1)          # M 监听到 BusRd：写回并降为 S
msi("m1", [(0, W, 0, 1), (1, R, 0), (0, W, 0, 2)], bus_upgr=1, flushes=1)     # 降为 S 之后再写要 BusUpgr
msi("m1", [(0, W, 0, 1), (1, W, 0, 2)], bus_rdx=2, flushes=1)                 # M 监听到 BusRdX：写回并作废
msi("m1", [(0, W, 0, 1), (1, W, 0, 2), (0, R, 0)], bus_rd=1, flushes=2)       # 作废之后再读要重新缺失
msi("m1", [(0, R, 0), (1, R, 0), (0, W, 0, 1), (1, R, 0)], bus_rd=3, bus_upgr=1, misses=3, hits=1)  # S 监听到 BusUpgr：作废
msi("m1", [(0, R, 0), (1, R, 0), (1, R, 0), (0, R, 0)], bus_rd=2, hits=2, flushes=0)               # S 监听到 BusRd：保持
# 替换：同一组里依次写 5 个块（地址相差 8192 字节），第 5 个会替换第 1 个，它是 M，要写回
five = [(0, W, 8192 * i, i) for i in range(5)]
msi("m1", five, writebacks=1, bus_rdx=5)
msi("m1", [(0, R, 8192 * i) for i in range(6)], writebacks=0)                 # S 的受害者直接丢弃

# ---- 与 Python 写的参考模型逐项比较（随机序列，块数不多，没有替换）----
def model(trace, cores, mesi):
    st, c = {}, dict(bus_rd=0, bus_rdx=0, bus_upgr=0, flushes=0, silent=0)
    for core, op, addr, *_ in trace:
        b = addr >> 6
        s = st.get((core, b))
        others = [o for o in range(cores) if o != core and (o, b) in st]
        if op == "R":
            if s: continue
            c["bus_rd"] += 1
            for o in others:
                c["flushes"] += st[(o, b)] == "M"
                st[(o, b)] = "S"
            st[(core, b)] = "S" if others or not mesi else "E"
        else:
            if s == "M": continue
            if s == "E": c["silent"] += 1; st[(core, b)] = "M"; continue
            c["bus_upgr" if s == "S" else "bus_rdx"] += 1
            for o in others:
                c["flushes"] += st[(o, b)] == "M"
                del st[(o, b)]
            st[(core, b)] = "M"
    return c

random.seed(7)
def rand_trace(cores, nblocks, n, stride=64):
    return [(random.randrange(cores), random.choice("RRW"), stride * random.randrange(nblocks),
             random.randrange(1000)) for _ in range(n)]
rt = [(c, o, a, v) if o == "W" else (c, o, a) for c, o, a, v in rand_trace(4, 60, 20000)]
for p, mesi in (("m1_4", False), ("m2_4", True)):
    r = run(p, lines(rt))
    want = model(rt, 4, mesi)
    check(f"{p} 与参考模型的事务数一致", all(r[k] == v for k, v in want.items() if k in r) and r["stale"] == 0, (r, want))

# ---- 随机序列，大量冲突和替换：读到的值始终最新，模拟器内部的不变式检查通过（失败会触发 assert）----
def heavy(cores):
    t = rand_trace(cores, 8, 30000, 8192) + rand_trace(cores, 300, 30000, 64)   # 前一半都挤在同一组里
    return lines([(c, o, a, v) if o == "W" else (c, o, a) for c, o, a, v in t])
for p, cores in (("m1_4", 4), ("m2_4", 4), ("m2_8", 8), ("m3_4", 4), ("m3_8", 8)):
    r = run(p, heavy(cores))
    check(f"{p} 大量冲突的随机序列没有读到过时的值", r["stale"] == 0 and r["loads"] > 20000, r)

# ---- 第 2 步：MESI 省去的总线事务 ----
priv = [(0, R, 64 * i) for i in range(64)] + [(0, W, 64 * i, i) for i in range(64)]
a, b = run("m1", lines(priv)), run("m2", lines(priv))
check("独占数据先读后写：MSI 要 128 次事务，MESI 只要 64 次",
      (a["transactions"], b["transactions"], a["bus_upgr"], b["bus_upgr"], b["silent"]) == (128, 64, 64, 0, 64), (a, b))
shared = [(c, R, 64 * i) for i in range(64) for c in (0, 1)]
check("两个核都只读时 MESI 与 MSI 事务数相同", run("m1", lines(shared))["transactions"] == run("m2", lines(shared))["transactions"] == 128)
msi("m2", [(0, R, 0), (1, R, 0), (0, W, 0, 1)], bus_upgr=1, silent=0)                  # 别人读过之后，E 已降为 S
msi("m2", [(0, R, 0), (1, W, 0, 1)], bus_rdx=1, flushes=0, bus_upgr=0)                 # E 监听到 BusRdX：作废，不用写回
msi("m2", [(0, R, 0), (0, W, 0, 1), (1, R, 0)], bus_rd=2, flushes=1, silent=1)        # E 悄悄变 M，之后与 M 一样
msi("m2", [(0, R, 8192 * i) for i in range(6)], writebacks=0)                         # E 的受害者直接丢弃
pp = [x for _ in range(100) for x in ((0, W, 0, 1), (1, R, 0))]
check("生产者消费者乒乓：MSI 与 MESI 每轮各 2 次事务（BusUpgr 加 BusRd）",
      run("m1", lines(pp))["transactions"] == run("m2", lines(pp))["transactions"] == 200)

# ---- 第 3 步：目录协议，逐类请求检查消息数 ----
def msgs(ops, prog="m3_8"):
    return run(prog, lines(ops))["messages"]
def delta(prefix, op, prog="m3_8"):
    return msgs(prefix + [op], prog) - msgs(prefix, prog)
check("读一个没有副本的块：2 条消息", delta([], (0, R, 0)) == 2)
check("读一个别的核已修改的块：4 条消息", delta([(1, W, 0, 5)], (0, R, 0)) == 4)
check("写一个没有副本的块：2 条消息", delta([], (0, W, 0, 1)) == 2)
check("写一个别的核已修改的块：4 条消息", delta([(1, W, 0, 5)], (0, W, 0, 1)) == 4)
for k in range(1, 7):
    sharers = [(c, R, 0) for c in range(1, k + 1)]
    check(f"写缺失，另有 {k} 个共享者：{2 + 2 * k} 条消息", delta(sharers, (0, W, 0, 1)) == 2 + 2 * k)
    check(f"升级，另有 {k} 个共享者：{2 + 2 * k} 条消息", delta([(0, R, 0)] + sharers, (0, W, 0, 1)) == 2 + 2 * k)
r = run("m3_8", lines([(0, R, 64 * i) for i in range(4)] + [(0, R, 8192 * i) for i in range(1, 5)]))
check("替换共享的块要发一条通知", r["put_s"] == 1, r)
r = run("m3_8", lines([(0, W, 8192 * i, i) for i in range(5)]))
check("替换已修改的块要写回并发一条通知", r["put_m"] == 1, r)
priv8 = [(c, W, 4096 * c + 64 * i, i) for i in range(64) for c in range(8)]
d, s = run("m3_8", lines(priv8)), run("m2_8", lines(priv8))
check("8 个核各写自己的数据：目录协议没有打扰任何别的核，监听协议每次事务都打扰 7 个",
      d["probes"] == 0 and d["messages"] == 2 * 512 and s["snoops"] == 7 * s["transactions"] == 7 * 512, (d, s))

# ---- 第 4 步：存储缓冲与 SB 石蕊测试 ----
def litmus(prog, mode):
    out = subprocess.run([f"./{prog}", mode], capture_output=True, text=True, check=True).stdout.split("\n")
    return {tuple(map(int, re.findall(r"r\d=(\d)", l))): int(l.split("=")[-1]) for l in out if l}
sc, tso = litmus("m4", "sc"), litmus("m4", "buffer")
check("m4 没有存储缓冲：不会出现 r1=r2=0", sc == {(0, 0): 0, (0, 1): 1, (1, 0): 1, (1, 1): 4}, sc)
check("m4 有存储缓冲：出现 r1=r2=0", tso[(0, 0)] > 0 and sum(tso.values()) == 80, tso)
# ---- 第 5 步：屏障 ----
f1, f2 = litmus("m5", "buffer"), litmus("m5", "sc")
check("m5 加了屏障：有存储缓冲也不会出现 r1=r2=0", f1[(0, 0)] == 0 and sum(f1.values()) == 70, f1)
check("m5 没有存储缓冲时屏障不改变结果集合", {k for k, v in f2.items() if v} == {(0, 1), (1, 0), (1, 1)}, f2)

# ---- 实测数据文件的格式与结论（数据与机器有关，不重新测量）----
fs = [l.split(",") for l in open("falseshare.csv").read().split()]
dist = {int(a): float(b) for a, b in fs[1:]}
check("falseshare.csv 格式正确", fs[0] == ["distance_bytes", "ns_per_increment"] and sorted(dist) == [8, 16, 32, 56, 64, 128])
check("falseshare.csv：同一个块里的两个计数器慢得多", min(dist[d] for d in (8, 16, 32, 56)) > 3 * max(dist[64], dist[128]), dist)
sbr = [l.split(",") for l in open("sb.csv").read().split()]
tot = {}
for v, t, n, z in sbr[1:]: tot[v] = tot.get(v, 0) + int(z)
check("sb.csv：宽松的原子操作出现 r1=r2=0，加屏障和顺序一致的版本一次也没有",
      sbr[0] == ["variant", "trial", "iterations", "both_zero"] and tot["relaxed"] > 1000 and tot["fence"] == tot["seq_cst"] == 0, tot)

# ---- 正文和幻灯片里的每一段 C 代码，必须逐字出现在某个代码文件中 ----
srcs = [open(f).read() for f in glob.glob("*.c") + glob.glob("*.h")]
srcs += [re.sub(r"(\S)[ \t]+//.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    for b in re.findall(r"```c\n(.*?)\n```", open(md).read(), re.S):
        if "\n" in b and not any(b in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", b.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
