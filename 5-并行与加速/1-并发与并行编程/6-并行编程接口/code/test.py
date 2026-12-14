"""编译并运行本小节各步的测量：python3 test.py

这台机器是共用的，别的负载会让绝对时间整体慢一两成，所以每个程序都把要比较的几种
情形交错着测、各自多轮取最快的一轮，断言也几乎只针对比值。区间两端留得足够宽，
正文引用的数字落在区间中间。MPI 的几次运行都带 --oversubscribe 和超时。
"""
import os, re, subprocess, sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
BASE = ["cc", "-std=c11", "-Wall", "-Wextra", "-Werror"]
VEC = ["-mavx2", "-mfma", "-ffp-contract=off"]
EXACT = 0.5822405264650125        # pi^2/12 - (ln 2)^2/2，四种接口算的都是这个数
ok = True


def chk(what, cond, detail=""):
    global ok
    print(("PASS" if cond else "FAIL"), what, "" if cond else detail)
    if not cond:
        ok = False


def build(out, src, flags, info=False):
    """编译一个版本。info 为真时同时取回 -fopt-info-vec 的报告"""
    cmd = BASE + flags + ["-o", out, src, "-lm"]
    if info:
        cmd.insert(1, "-fopt-info-vec-all")
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        print("FAIL 编译失败", out, r.stderr[-400:])
        sys.exit(1)
    return r.stderr


def run(cmd, timeout=600, env=None):
    """跑一次，把输出的每一行按 k=v 解析成一个字典，整体返回字典的列表"""
    e = dict(os.environ)
    e.update(env or {})
    out = subprocess.run(cmd, capture_output=True, text=True, check=True,
                         timeout=timeout, env=e).stdout
    rows = []
    for line in out.strip().split("\n"):
        d = {}
        for tok in line.split():
            if "=" in tok:
                k, v = tok.split("=", 1)
                try:
                    d[k] = float(v) if ("." in v or "e" in v) else int(v)
                except ValueError:
                    d[k] = v
        rows.append(d)
    return rows


def near(x, want=EXACT, tol=1e-6):
    return abs(x - want) < tol


# 第 0 步：同一份源码用四组选项各编一次，看编译器自己向量化到什么程度
reports = {
    "o2": build("v0_o2", "v0.c", ["-O2"], info=True),
    "o3": build("v0_o3", "v0.c", ["-O3"], info=True),
    "native": build("v0_nat", "v0.c", ["-O3", "-march=native"], info=True),
    "fast": build("v0_fast", "v0.c", ["-O3", "-march=native", "-ffast-math"], info=True),
}
loop = [l for l in reports["o2"].split("\n") if "v0.c:10" in l]
chk("v0 -O2 报告这个循环没有被向量化",
    any("couldn't vectorize loop" in l for l in loop), loop[:2])
chk("v0 -O3 向量化成 16 字节的向量",
    "loop vectorized using 16 byte vectors" in reports["o3"]
    and "32 byte" not in reports["o3"])
chk("v0 -O3 -march=native 向量化成 32 字节的向量",
    "loop vectorized using 32 byte vectors" in reports["native"])
t0 = {k: run(["./" + v])[0] for k, v in
      (("o2", "v0_o2"), ("o3", "v0_o3"), ("native", "v0_nat"), ("fast", "v0_fast"))}
chk("v0 四个版本算出的都是 Li2(1/2)", all(near(r["val"]) for r in t0.values()), t0)
chk("v0 串行基准 0.07 到 0.20 秒", 0.07 <= t0["o2"]["wall"] <= 0.20, t0["o2"])
s_o3 = t0["o2"]["wall"] / t0["o3"]["wall"]
s_nat = t0["o2"]["wall"] / t0["native"]["wall"]
s_fast = t0["o2"]["wall"] / t0["fast"]["wall"]
chk("v0 -O3 比 -O2 快 2.5 到 5.5 倍", 2.5 <= s_o3 <= 5.5, s_o3)
chk("v0 -march=native 再快一截，总共 4 到 9 倍", 4.0 <= s_nat <= 9.0 and s_nat > s_o3, s_nat)
chk("v0 允许重排加法次序之后 10 到 26 倍", 10.0 <= s_fast <= 26.0 and s_fast > s_nat, s_fast)

# 第 1 步：手写的向量版本，宽度翻倍时时间减半
build("v1", "v1.c", ["-O2"] + VEC)
rows = run(["./v1"])
m = {r["mode"]: r for r in rows if "mode" in r}
chk("v1 长度不是向量宽度整数倍时向量版与标量版结果一致", rows[0]["tailchk"] == 1, rows[0])
chk("v1 七个版本算出的都是 Li2(1/2)", all(near(r["val"]) for r in m.values()), m)
chk("v1 128 位两条车道：1.6 到 2.1 倍", 1.6 <= m["sse"]["speedup"] <= 2.1, m["sse"])
chk("v1 256 位四条车道：3.2 到 4.3 倍", 3.2 <= m["avx"]["speedup"] <= 4.3, m["avx"])
chk("v1 四条车道明显快过两条", m["avx"]["speedup"] / m["sse"]["speedup"] >= 1.7,
    (m["sse"], m["avx"]))
chk("v1 换成 FMA 略快，3.4 到 4.8 倍",
    3.4 <= m["fma"]["speedup"] <= 4.8 and m["fma"]["speedup"] > m["avx"]["speedup"] * 0.98,
    m["fma"])
chk("v1 四个累加器填满流水线之后 8 到 17 倍", 8.0 <= m["fma4"]["speedup"] <= 17.0, m["fma4"])
chk("v1 数据对齐时不要求对齐的装载指令一样快",
    0.93 <= m["loadu"]["wall"] / m["avx"]["wall"] <= 1.07, (m["avx"], m["loadu"]))
chk("v1 基址差 8 个字节时慢不到一成",
    0.95 <= m["unaligned"]["wall"] / m["avx"]["wall"] <= 1.12, m["unaligned"])

# 对齐要求由硬件强制：要求对齐的装载指令遇上没对齐的地址会被硬件打断
build("align", "align.c", ["-O2", "-mavx2"])
good = subprocess.run(["./align", "0"], capture_output=True, text=True, timeout=60)
bad = subprocess.run(["./align", "1"], capture_output=True, text=True, timeout=60)
chk("align 地址对齐时装载成功", good.returncode == 0 and "loaded=1" in good.stdout, good.stdout)
chk("align 地址差 8 个字节时进程被信号打断", bad.returncode == -11,
    (bad.returncode, bad.stdout))

# 第 2 步：OpenMP。一行指示符拿到的加速比与 5.1.1 手写线程的那一版相当
build("v2", "v2.c", ["-O2", "-fopenmp"])
rows = run(["./v2", "par"])
ser = rows[0]
tab = {r["p"]: r for r in rows[1:]}
chk("v2 各线程数算出的都是 Li2(1/2)",
    near(ser["val"]) and all(near(r["val"]) for r in tab.values()), tab)
chk("v2 一条线程与串行基准相当", 0.92 <= ser["wall"] / tab[1]["wall"] <= 1.08, tab[1])
chk("v2 两条线程 1.70 到 2.10 倍", 1.70 <= tab[2]["speedup"] <= 2.10, tab[2])
chk("v2 四条线程 1.60 到 2.30 倍，效率掉到一半上下",
    1.60 <= tab[4]["speedup"] <= 2.30 and tab[4]["eff"] <= 0.60, tab[4])
chk("v2 二到四的增益远小于一到二", tab[4]["speedup"] / tab[2]["speedup"] < 1.35, (tab[2], tab[4]))

smt = {r.get("p"): r for r in run(["./v2", "par"],
                                  env={"OMP_PLACES": "threads", "OMP_PROC_BIND": "close"})
       if "p" in r}
chk("v2 两条线程落在同一个物理核的两份现场上时只剩 1.30 倍以内",
    smt[2]["speedup"] <= 1.30, smt[2])

rows = run(["./v2", "scope"])
runs = [r for r in rows if "race" in r]
accs = {r["acc"]: r for r in rows if "acc" in r}
chk("v2 忘记归约子句的版本每次都算错", all(abs(r["race"] - EXACT) > 0.05 for r in runs), runs[0])
chk("v2 忘记归约子句的版本答案还不稳定", len({round(r["race"], 12) for r in runs}) > 1,
    [r["race"] for r in runs])
chk("v2 中间变量按规范是共享的，本机编译出来的结果却是对的",
    all(near(r["shared"]) for r in runs), runs[0])
chk("v2 归约子句与自己开部分和数组一样快",
    0.90 <= accs["reduction"]["wall"] / accs["array"]["wall"] <= 1.10, accs)
chk("v2 每次迭代都写共享数组时伪共享吃掉 1.25 到 2.20 倍",
    1.25 <= accs["false"]["wall"] / accs["reduction"]["wall"] <= 2.20, accs)

rows = run(["./v2", "sched"])
sch = {(r["p"], r["sched"]): r for r in rows if "sched" in r}
chk("v2 三种调度算出的都是 Li2(1/2)", all(near(r["val"]) for r in sch.values()))
chk("v2 负载不均时静态调度明显落后，两条线程只有 1.15 到 1.55 倍",
    1.15 <= sch[(2, "static")]["speedup"] <= 1.55, sch[(2, "static")])
chk("v2 两条线程下动态与导引都拿到 1.70 倍以上",
    sch[(2, "dynamic")]["speedup"] >= 1.70 and sch[(2, "guided")]["speedup"] >= 1.70,
    (sch[(2, "dynamic")], sch[(2, "guided")]))
chk("v2 动态调度至少比静态快 1.2 倍",
    sch[(2, "static")]["wall"] / sch[(2, "dynamic")]["wall"] >= 1.2, sch)

# 第 3 步：向量与线程叠加
build("v3", "v3.c", ["-O2", "-fopenmp"] + VEC)
rows = run(["./v3"])
c = {(r["kind"], r["p"]): r for r in rows}
chk("v3 算术受限的那个核算出的都是 Li2(1/2)",
    all(near(c[(k, p)]["val"]) for k in ("scalar", "vector") for p in range(1, 5)))
chk("v3 只向量化：9 到 16 倍", 9.0 <= c[("vector", 1)]["speedup"] <= 16.0, c[("vector", 1)])
chk("v3 只多线程：1.6 到 2.3 倍", 1.6 <= c[("scalar", 4)]["speedup"] <= 2.3, c[("scalar", 4)])
chk("v3 两者叠加 18 到 40 倍", 18.0 <= c[("vector", 4)]["speedup"] <= 40.0, c[("vector", 4)])
prod = c[("vector", 1)]["speedup"] * c[("scalar", 4)]["speedup"]
chk("v3 叠加的倍数与两者之积相差不到三成",
    0.7 <= c[("vector", 4)]["speedup"] / prod <= 1.3, (prod, c[("vector", 4)]))
chk("v3 只加一次的那个循环，向量化的收益小得多",
    c[("plain_vector", 1)]["speedup"] < c[("vector", 1)]["speedup"] / 3.0,
    (c[("plain_vector", 1)], c[("vector", 1)]))
chk("v3 只加一次时四条线程的向量版带宽 15 到 45 GB/s",
    15.0 <= c[("plain_vector", 4)]["gbs"] <= 45.0, c[("plain_vector", 4)])
chk("v3 只加一次的那个循环算出的是 1/8",
    all(abs(c[(k, p)]["val"] - 0.125) < 1e-12
        for k in ("plain", "plain_vector") for p in range(1, 5)))

# 第 4 步：MPI。进程间不共享地址空间，部分和要显式地搬
r = subprocess.run(["mpicc", "-std=c11", "-O2", "-Wall", "-Wextra", "-Werror",
                    "-o", "v4", "v4.c", "-lm"], capture_output=True, text=True)
chk("v4 mpicc 编译通过", r.returncode == 0, r.stderr[-300:])
mpi = {}
for n in (1, 2, 4):
    row = run(["mpirun", "--oversubscribe", "-np", str(n), "./v4"], timeout=600)[0]
    mpi[n] = row
chk("v4 各个进程数算出的都是 Li2(1/2)", all(near(r["val"]) for r in mpi.values()), mpi)
chk("v4 点对点汇总与归约汇总得到同一个数",
    all(abs(r["val"] - r["p2p_val"]) < 1e-12 for r in mpi.values()), mpi)
chk("v4 两个进程 1.70 到 2.10 倍",
    1.70 <= mpi[1]["compute"] / mpi[2]["slowest"] <= 2.10, (mpi[1], mpi[2]))
chk("v4 四个进程不再更快", mpi[4]["slowest"] / mpi[2]["slowest"] >= 0.85, (mpi[2], mpi[4]))
chk("v4 一次只含一个数的归约要 0.2 到 30 微秒",
    all(0.2 <= mpi[n]["reduce_us"] <= 30 for n in (2, 4)), mpi)

# 第 5 步：协程。创建代价比线程低两个数量级
r = subprocess.run(["go", "build", "-o", "v5", "v5.go"], capture_output=True, text=True)
chk("v5 go build 通过", r.returncode == 0, r.stderr[-300:])
rows = run(["./v5"], timeout=600)
gser = rows[0]
gtab = {r["p"]: r for r in rows if "p" in r}
spawn = [r for r in rows if "spawn_us" in r][0]
chk("v5 各个 GOMAXPROCS 下算出的都是 Li2(1/2)",
    near(gser["val"]) and all(near(r["val"]) for r in gtab.values()), gtab)
chk("v5 Go 的串行版与 C 的 -O2 版相差不到三成",
    0.7 <= gser["wall"] / t0["o2"]["wall"] <= 1.4, (gser, t0["o2"]))
chk("v5 两条工作线程 1.60 到 2.20 倍", 1.60 <= gtab[2]["speedup"] <= 2.20, gtab[2])
chk("v5 四条工作线程 1.60 到 2.40 倍", 1.60 <= gtab[4]["speedup"] <= 2.40, gtab[4])
chk("v5 创建并汇合一个协程 0.1 到 3 微秒", 0.1 <= spawn["spawn_us"] <= 3.0, spawn)
chk("v5 协程的创建代价比 4.1.6 测得的 41.5 微秒低至少 20 倍",
    41.5 / spawn["spawn_us"] >= 20, spawn)

# 正文和幻灯片里的每一段代码，必须逐字出现在某个源文件中（单行示意除外）
srcs = []
for f in sorted(os.listdir(".")):
    if f.endswith((".c", ".h", ".go")):
        srcs.append(open(f, encoding="utf-8").read())
srcs += [re.sub(r"(\S)[ \t]+(//|/\*).*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    for blk in re.findall(r"```(?:c|go)\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
