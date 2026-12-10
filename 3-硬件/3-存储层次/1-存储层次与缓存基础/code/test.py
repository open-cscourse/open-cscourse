"""编译并测试各阶段的缓存模拟器：python3 test.py
chase.c 是在真实机器上测量延迟的程序，结果因机器而异，所以这里只检查它能编译、
数据文件 latency.csv 的格式正确，不重新运行它。"""
import subprocess, os, sys, random, re, glob
os.chdir(os.path.dirname(os.path.abspath(__file__)))

CC = ["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O1"]
for s in range(7):
    subprocess.run(CC + ["-o", f"c{s}", f"c{s}.c", "trace.c", "main.c"], check=True)
subprocess.run(CC + ["-o", "chase", "chase.c"], check=True)

def run(stage, *args, trace=None):
    out = subprocess.run([f"./c{stage}", *map(str, args)], input=trace, capture_output=True,
                         text=True, check=True).stdout.split()
    return {k: float(v) for k, v in (kv.split("=") for kv in out)}

ok = True
def check(name, cond, info=""):
    global ok
    print("PASS" if cond else "FAIL", name, "" if cond else info)
    ok &= bool(cond)

def lines(ops):                       # [(W 或 R, 地址)] 变成 main.c 读取的文本
    return "".join(f"{o} {a:#x}\n" for o, a in ops)

# ---- 第 0 步：每次访存都付出主存延迟 ----
r = run(0, "trace", trace=lines([("R", 64 * i) for i in range(1000)]))
check("c0 每次访存 100 周期", r["cycles"] == 100_000 and r["hits"] == 0, r)

# ---- 第 1 步：直接映射。行优先每 8 次访问缺失 1 次，列优先每次都缺失 ----
r = run(1, "rows", 256)
check("c1 行优先命中率 7/8", r["hit_rate"] == 0.875, r)
r = run(1, "cols", 1024)
check("c1 列优先几乎每次缺失", r["hit_rate"] < 0.001, r)
# 地址 0 和 32768 的块映射到同一个索引，交替访问时互相替换
ping = lines([("R", 0), ("R", 32768)] * 100)
check("c1 两个块抢同一行，一次也不命中", run(1, "trace", trace=ping)["hits"] == 0)
# ---- 第 2 步：组相联。同样的访问序列现在只在开头缺失两次 ----
check("c2 4 路组相联消除了冲突", run(2, "trace", trace=ping)["misses"] == 2)
# 列优先遍历 256×256：步长 2048 字节，直接映射和 4 路都只用到很少几个组
check("c2 步长为 2 的幂时列优先仍几乎全缺失", run(2, "cols", 256)["hit_rate"] < 0.001)

# ---- 第 3 步：LRU。热块 X0 与 4 个冲突块交替访问 ----
X = [8192 * i for i in range(5)]            # 8192 字节：地址相差这么多的块落在同一组
hot = lines([("R", X[0] if k % 2 == 0 else X[1 + k // 2 % 4]) for k in range(800)])
r2, r3 = run(2, "trace", trace=hot), run(3, "trace", trace=hot)
check("c3 LRU 一直保留热块", r3["hits"] == 400 - 1, r3)
check("c2 轮流替换会把热块也替换掉", r2["hits"] < r3["hits"], (r2, r3))

# ---- 与 Python 写的参考实现逐项比较，随机访存序列 ----
def reference(trace, ways, policy, sets=128, writeback=False):
    sets_ = [[] for _ in range(sets)]      # 每组一个列表，列表头是最先进入（或最久未用）的块
    hits = misses = wbs = 0
    for op, a in trace:
        blk = a >> 6; s = sets_[blk % sets]
        e = next((x for x in s if x[0] == blk), None)
        if e:
            hits += 1
            if policy == "lru": s.remove(e); s.append(e)
            if op == "W": e[1] = True
        else:
            misses += 1
            if len(s) == ways:
                if s[0][1] and writeback: wbs += 1
                s.pop(0)
            s.append([blk, op == "W"])
    return hits, misses, wbs

random.seed(1)
rnd = [(random.choice("RRW"), 64 * random.choice([random.randrange(300), 128 * random.randrange(8)]))
       for _ in range(30000)]
txt = lines(rnd)
r = run(1, "trace", trace=txt)
check("c1 与参考实现一致", (r["hits"], r["misses"]) == reference(rnd, 1, "fifo", sets=512)[:2], r)
r = run(2, "trace", trace=txt)
check("c2 与参考实现一致", (r["hits"], r["misses"]) == reference(rnd, 4, "fifo")[:2], r)
r = run(3, "trace", trace=txt)
check("c3 与参考实现一致", (r["hits"], r["misses"]) == reference(rnd, 4, "lru")[:2], r)
r = run(4, "trace", trace=txt)
h, m, w = reference(rnd, 4, "lru", writeback=True)
check("c4 与参考实现一致", (r["hits"], r["misses"], r["writebacks"]) == (h, m, w), r)

# ---- 第 4 步：写回。对 64 KiB 连续地址各写一次 8 字节 ----
st = lines([("W", 8 * i) for i in range(8192)])
r = run(4, "trace", trace=st)
check("c4 每个块写 8 次只写回 1 次", r["writebacks"] == 512 and r["hits"] == 8192 - 1024, r)

# ---- 第 5 步：缺失分类 ----
r = run(5, "rows", 256)
check("c5 行优先只有强制缺失", r["compulsory"] == 8192 and r["capacity"] == r["conflict"] == 0, r)
r = run(5, "cols", 256)
check("c5 256 列优先遍历的缺失全是冲突缺失",
      r["compulsory"] == 8192 and r["capacity"] == 0 and r["conflict"] == 65536 - 8192, r)
r = run(5, "cols", 1024)
check("c5 1024 列优先遍历的缺失主要是容量缺失", r["conflict"] == 0 and r["capacity"] > 9e5, r)
for args in (("matmul", 128), ("blocked", 128, 16)):
    r = run(5, *args)
    check(f"c5 {args} 三类缺失之和等于缺失数", r["compulsory"] + r["capacity"] + r["conflict"] == r["misses"], r)

# 把 c5.c 改成同样容量的直接映射缓存（9 位索引、1 路），分块矩阵乘法的冲突缺失大幅增加
open("d5.c", "w").write(open("c5.c").read().replace("INDEX_BITS = 7, WAYS = 4", "INDEX_BITS = 9, WAYS = 1"))
subprocess.run(CC + ["-o", "d5", "d5.c", "trace.c", "main.c"], check=True)
out = subprocess.run(["./d5", "blocked", "128", "16"], capture_output=True, text=True, check=True).stdout.split()
dm = {k: float(v) for k, v in (kv.split("=") for kv in out)}
check("直接映射下分块矩阵乘法的冲突缺失超过 10 万次", dm["conflict"] == 179952 and dm["hit_rate"] < 0.96, dm)

# ---- 矩阵乘法的命中率：朴素版 B 按列访问几乎全缺失，分块后绝大多数命中 ----
naive, blk = run(4, "matmul", 128), run(4, "blocked", 128, 16)
check("c4 朴素矩阵乘法命中率约 1/2（A 全命中，B 全缺失）", 0.45 < naive["hit_rate"] < 0.52, naive)
check("c4 分块矩阵乘法命中率超过 98%", blk["hit_rate"] > 0.98, blk)
check("c4 分块使总周期数至少减少为十分之一", blk["cycles"] * 10 < naive["cycles"], (naive, blk))
check("c1 直接映射下分块的命中率低于 4 路", run(1, "blocked", 128, 16)["hit_rate"] < blk["hit_rate"] - 0.02)

# ---- 第 6 步：两级缓存，实测平均访存时间与公式一致 ----
for args in (("rows", 256), ("cols", 256), ("matmul", 128), ("blocked", 128, 16)):
    r = run(6, *args)
    check(f"c6 {args} AMAT 公式成立", abs(r["amat"] - r["formula"]) < 1e-6, r)
r = run(6, "matmul", 128)
one = run(4, "matmul", 128)
b6 = run(6, "blocked", 128, 16)
check("c6 分块矩阵乘法：L1 缺失率不到 1%，L2 局部缺失率较高，AMAT 接近 L1 命中时间",
      b6["l1_miss"] < 0.01 and b6["l2_miss"] > 0.1 and b6["amat"] < 4.3, b6)
check("c6 加入 L2 后朴素矩阵乘法的平均访存时间下降到五分之一以下",
      r["amat"] * 5 < one["cycles"] / one["accesses"] and r["l1_miss"] > 0.4 and r["l2_miss"] < 0.01, r)

# ---- 实测数据文件的格式（数据与机器有关，不重新测量）----
rows = [l.split(",") for l in open("latency.csv").read().split()]
check("latency.csv 格式正确", rows[0] == ["size_bytes", "ns_per_access"] and len(rows) > 20 and
      all(float(a) > 0 and float(b) > 0 for a, b in rows[1:]))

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
