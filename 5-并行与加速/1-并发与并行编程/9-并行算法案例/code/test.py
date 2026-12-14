"""编译并运行本小节各步的测量：python3 test.py

这台机器是共用的，别的负载会让绝对时间整体变慢一两成，所以每个程序都把要比较的几种情形
交错着测、各自多轮取最快的一轮，断言也几乎只针对比值，不针对绝对时间。每次运行都带超时。
"""
import glob, os, re, subprocess, sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
CC = ["cc", "-std=c11", "-O2", "-Wall", "-Wextra", "-Werror", "-pthread"]
ok = True


def run(step, args=(), timeout=900):
    """跑一次，把输出的每一行按 k=v 解析成一个字典，整体返回字典的列表"""
    out = subprocess.run(["./" + step, *args], capture_output=True, text=True,
                         check=True, timeout=timeout).stdout
    rows = []
    for line in out.strip().split("\n"):
        d = {}
        for tok in line.split():
            if "=" in tok:
                k, v = tok.split("=", 1)
                try:
                    d[k] = float(v) if ("." in v or "e-" in v) else int(v)
                except ValueError:
                    d[k] = v
        rows.append(d)
    return rows


def chk(what, cond, detail=""):
    global ok
    print(("PASS" if cond else "FAIL"), what, "" if cond else detail)
    if not cond:
        ok = False


for s in ("s0", "s1", "s2", "s3"):
    subprocess.run(CC + ["-o", s, s + ".c", "-lm"], check=True)

# 第 0 步：归并排序的派生汇合版。左右两半工作量相同，所以粒度曲线是平的；
# 归并那一步串行，它贡献的深度约为串行时间的十分之一，并行度因此只有十上下。
m = {}
for p in (1, 2, 4):
    rows = run("s0", [str(p)])
    head, tail = rows[0], rows[-1]
    g = [r for r in rows[1:-1] if "grain" in r]
    m[p] = (head, g, tail)
    chk("s0 p=%d 各个粒度的结果与串行逐位相同" % p, all(r["same"] == 1 for r in g), g)
    chk("s0 p=%d 归并链占串行时间的 8%% 到 14%%" % p, 0.08 <= tail["spanfrac"] <= 0.14, tail)
    chk("s0 p=%d 并行度 W/D 在 7 到 14 之间" % p, 7 <= tail["parallelism"] <= 14, tail)
chk("s0 一条线程时派生不带来任何变化", all(0.93 <= r["speedup"] <= 1.07 for r in m[1][1]), m[1][1])
best2 = max(m[2][1], key=lambda r: r["speedup"])
chk("s0 两条线程最快的一档在 1.85 倍以上", best2["speedup"] >= 1.85, best2)
chk("s0 两条线程完全不派生的那一档退回串行", 0.93 <= m[2][1][0]["speedup"] <= 1.07, m[2][1][0])
flat = [r for r in m[2][1] if r["grain"] < m[2][0]["n"]]
chk("s0 只要派生，六个数量级的粒度上加速比都在最好的一档的 95% 以上",
    all(r["speedup"] >= 0.95 * best2["speedup"] for r in flat), flat)
chk("s0 四条线程 1.95 倍以上", max(r["speedup"] for r in m[4][1]) >= 1.95, m[4][1])
chk("s0 归并链的长度与线程数无关",
    max(m[p][2]["mergespan"] for p in m) / min(m[p][2]["mergespan"] for p in m) <= 1.30,
    [m[p][2]["mergespan"] for p in m])

# 第 1 步：采样排序。桶数越多深度越小，而计数与散布两遍的代价越大；
# 偏斜输入上按值域等分的边界把所有元素塞进一个桶，深度退回串行。
s1 = {}
for p in (1, 2, 4):
    rows = run("s1", [str(p)])
    cur = None
    for r in rows:
        if "dist" in r:
            cur = r["dist"]
            s1[(p, cur, "serial")] = r["serial"]
        else:
            s1[(p, cur, r["pivots"], r["b"], r["o"])] = r
    chk("s1 p=%d 各种配置排出来的结果都与参照逐位相同" % p,
        all(v["same"] == 1 for k, v in s1.items() if k[0] == p and len(k) == 5), p)

u2 = {k[3]: v for k, v in s1.items() if k[:3] == (2, "uni", "sample") and k[4] == 256}
chk("s1 两条线程两个桶 1.6 到 1.8 倍", 1.6 <= u2[2]["speedup"] <= 1.8, u2[2])
chk("s1 桶数从 2 加到 128，深度降到五十分之一以下",
    u2[128]["depth"] * 50 <= u2[2]["depth"], (u2[2]["depth"], u2[128]["depth"]))
chk("s1 桶数加大之后总时间反而变慢，因为计数与散布各要多走一遍",
    u2[128]["t"] > u2[32]["t"] > u2[8]["t"] > u2[2]["t"], [u2[k]["t"] for k in sorted(u2)])
chk("s1 计数与散布的代价随桶数上升", u2[128]["count"] >= 2.2 * u2[8]["count"],
    (u2[8]["count"], u2[128]["count"]))
ov = {k[4]: v for k, v in s1.items() if k[:3] == (2, "uni", "sample") and k[3] == 32}
chk("s1 只取一倍样本时最大的桶是平均桶的 2.5 倍以上", ov[1]["maxbuck"] >= 2.5, ov[1])
chk("s1 过采样 16 倍降到 2 倍以内，256 倍降到 1.3 倍以内",
    ov[16]["maxbuck"] <= 2.0 and ov[256]["maxbuck"] <= 1.3, (ov[16], ov[256]))
rng = s1[(2, "skew", "range", 32, 256)]
chk("s1 偏斜输入上按值域等分，32 个桶里只有一个非空", rng["maxbuck"] >= 0.9 * 32, rng)
chk("s1 这时深度退回整个数组的串行排序，加速比掉到 1 以下", rng["speedup"] <= 1.05, rng)
chk("s1 同样的输入换成采样定边界，最大的桶在 1.3 倍以内",
    s1[(2, "skew", "sample", 32, 256)]["maxbuck"] <= 1.3, s1[(2, "skew", "sample", 32, 256)])
w1 = s1[(1, "uni", "sample", 64, 256)]
chk("s1 采样排序的工作量比归并排序多两成到六成",
    1.2 <= w1["t"] / s1[(1, "uni", "serial")] <= 1.6, (w1["t"], s1[(1, "uni", "serial")]))
chk("s1 64 个桶时它的并行度是归并排序的八倍以上",
    w1["t"] / w1["depth"] >= 8 * m[1][2]["parallelism"], (w1["t"] / w1["depth"],
                                                         m[1][2]["parallelism"]))

# 第 2 步：压缩行存储的稀疏矩阵向量乘。算术强度每字节 0.25 次浮点运算；
# 长行的累加链要靠多个累加器打散；行的非零元个数不等时按行平均分配就不均。
s2 = {}
for p in (1, 2, 4):
    rows = run("s2", [str(p)])
    cur = None
    for r in rows:
        if "matrix" in r:
            cur = r["matrix"]
            s2[(p, cur, "head")] = r
        elif "serial" in r:
            s2[(p, cur, "acc", r["acc"])] = r
        else:
            s2[(p, cur, r["acc"], r["split"])] = r
chk("s2 算术强度是每字节 0.25 次浮点运算",
    all(v["flops/byte"] == 0.25 for k, v in s2.items() if k[2] == "head"))
chk("s2 一条线程顺序读到 9 到 13 GB/s", 9 <= s2[(1, "hub", "head")]["streamgb"] <= 13,
    s2[(1, "hub", "head")])
chk("s2 两条线程就把带宽吃满，四条线程不再增加",
    s2[(2, "hub", "head")]["streamgb"] >= 1.5 * s2[(1, "hub", "head")]["streamgb"]
    and s2[(4, "hub", "head")]["streamgb"] <= 1.25 * s2[(2, "hub", "head")]["streamgb"],
    [s2[(p, "hub", "head")]["streamgb"] for p in (1, 2, 4)])
chk("s2 一个累加器时每个非零元 1.3 到 1.7 纳秒",
    1.3 <= s2[(1, "hub", "acc", 1)]["ns/nnz"] <= 1.7, s2[(1, "hub", "acc", 1)])
chk("s2 长行上换四个累加器快 1.4 倍以上",
    s2[(1, "hub", "acc", 1)]["ns/nnz"] >= 1.4 * s2[(1, "hub", "acc", 4)]["ns/nnz"],
    (s2[(1, "hub", "acc", 1)], s2[(1, "hub", "acc", 4)]))
chk("s2 短行上展开几乎没有用，因为链本来就短",
    s2[(1, "rand", "acc", 1)]["ns/nnz"] <= 1.2 * s2[(1, "rand", "acc", 4)]["ns/nnz"],
    (s2[(1, "rand", "acc", 1)], s2[(1, "rand", "acc", 4)]))
for p, lo in ((2, 1.6), (4, 2.5)):
    chk("s2 幂律矩阵按行平均分配，p=%d 时最大的一份是平均的 %.1f 倍以上" % (p, lo),
        s2[(p, "hub", 1, "row")]["maxpart"] >= lo, s2[(p, "hub", 1, "row")])
    chk("s2 按非零元平均分配之后忙闲不均降到 1.2 以内",
        s2[(p, "hub", 1, "nnz")]["imbal"] <= 1.2, s2[(p, "hub", 1, "nnz")])
chk("s2 两条线程上按行分配只有 1.3 倍以下，按非零元分配 1.7 倍以上",
    s2[(2, "hub", 1, "row")]["speedup"] <= 1.3 and s2[(2, "hub", 1, "nnz")]["speedup"] >= 1.7,
    (s2[(2, "hub", 1, "row")], s2[(2, "hub", 1, "nnz")]))
chk("s2 随机度数的矩阵上两种分配一样好",
    abs(s2[(2, "rand", 1, "row")]["t"] / s2[(2, "rand", 1, "nnz")]["t"] - 1) <= 0.15,
    (s2[(2, "rand", 1, "row")], s2[(2, "rand", 1, "nnz")]))
best = s2[(2, "hub", 4, "nnz")]
chk("s2 最快的一档用掉带宽上限的六成以上",
    best["gbytes"] >= 0.6 * s2[(2, "hub", "head")]["streamgb"],
    (best["gbytes"], s2[(2, "hub", "head")]["streamgb"]))

# 第 3 步：五点模板。朴素版每轮搬一遍整张网格，加到两条线程就卡在带宽上；
# 梯形分块多算两成的格点，把访存换成缓存命中，并行时反超。
s3 = {}
for p in (1, 2, 4):
    for cfg in (["128", "8"], ["160", "16"]):
        rows = run("s3", [str(p), *cfg])
        for r in rows[1:]:
            s3[(p, int(cfg[1]), r["kind"])] = r
chk("s3 分块版与朴素版的结果逐位相同",
    all(v["same"] == 1 for v in s3.values()), [k for k, v in s3.items() if v["same"] != 1])
chk("s3 朴素版一条线程每格 1.3 到 1.7 纳秒",
    1.3 <= s3[(1, 16, "naive")]["ns/cell"] <= 1.7, s3[(1, 16, "naive")])
chk("s3 朴素版两条线程 1.45 到 1.70 倍", 1.45 <= s3[(2, 16, "naive")]["speedup"] <= 1.70,
    s3[(2, 16, "naive")])
chk("s3 朴素版加到四条线程不再变快",
    s3[(4, 16, "naive")]["speedup"] <= 1.1 * s3[(2, 16, "naive")]["speedup"],
    (s3[(2, 16, "naive")], s3[(4, 16, "naive")]))
chk("s3 一块连做 16 轮要多算一成半到三成的格点",
    1.15 <= s3[(1, 16, "block")]["extra"] <= 1.30, s3[(1, 16, "block")])
chk("s3 分块版在一条线程上更慢",
    s3[(1, 16, "block")]["serial"] >= 1.08 * s3[(1, 16, "naive")]["serial"],
    (s3[(1, 16, "naive")], s3[(1, 16, "block")]))
chk("s3 分块版两条线程 1.9 倍以上", s3[(2, 16, "block")]["speedup"] >= 1.9, s3[(2, 16, "block")])
chk("s3 两条线程上分块版的绝对时间已经反超朴素版",
    s3[(2, 16, "block")]["t"] <= s3[(2, 16, "naive")]["t"], (s3[(2, 16, "naive")],
                                                            s3[(2, 16, "block")]))
chk("s3 四条线程上分块版比朴素版的串行快 1.7 倍以上",
    s3[(4, 16, "block")]["vs_naive"] >= 1.7, s3[(4, 16, "block")])
chk("s3 一块连做 8 轮时同样成立",
    s3[(4, 8, "block")]["vs_naive"] >= 1.6 and s3[(2, 8, "block")]["speedup"] >= 1.8,
    (s3[(2, 8, "block")], s3[(4, 8, "block")]))

# 正文和幻灯片里的每一段代码，必须逐字出现在某个源文件中（单行示意除外）
srcs = [open(f, encoding="utf-8").read() for f in glob.glob("*.c") + glob.glob("*.h")]
srcs += [re.sub(r"(\S)[ \t]+(//|/\*).*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    for blk in re.findall(r"```c\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
