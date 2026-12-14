"""编译并运行本小节各步的测量：python3 test.py

这台机器是共用的，别的负载会让绝对时间整体变慢一两成，所以每个程序都把要比较的几种情形
交错着测、各自多轮取最快的一轮，断言也几乎只针对比值，不针对绝对时间。区间两端留得足够宽，
正文引用的数字落在区间中间。每次运行都带超时。
"""
import glob, os, re, subprocess, sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
CC = ["cc", "-std=c11", "-O2", "-Wall", "-Wextra", "-Werror", "-pthread"]
CXX = ["g++", "-std=c++17", "-O2", "-Wall", "-Wextra", "-Werror", "-pthread"]
ok = True


def build(step):
    cmd = (CXX + ["-o", step, step + ".cpp"]) if step == "cpp" else (CC + ["-o", step, step + ".c"])
    subprocess.run(cmd, check=True)


def run(step, args, timeout=900):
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
                    d[k] = float(v) if "." in v else int(v)
                except ValueError:
                    d[k] = v
        rows.append(d)
    return rows


def chk(what, cond, detail=""):
    global ok
    print(("PASS" if cond else "FAIL"), what, "" if cond else detail)
    if not cond:
        ok = False


HITS = 78539082          # 一亿个样本里落在单位圆内的个数，与划分方式无关，各步必须一致

for s in ("p0", "p1", "p2", "p3", "p4", "p5", "cpp"):
    build(s)

# 第 0 步：两条线程挤在同一个逻辑处理器上时墙上时间与串行一样，分在两个物理核上才减半
rows = run("p0", [])
head, m = rows[0], {r["mode"]: r for r in rows[1:]}
chk("p0 三种情形的命中数与圆周率一致",
    head["hits"] == HITS and head["same"] == 1 and abs(head["pi"] - 3.141593) < 1e-4, head)
chk("p0 串行基准 0.4 到 1.2 秒", 0.4 <= m["base"]["wall"] <= 1.2, m["base"])
chk("p0 并发而不并行：墙上时间与处理器时间都不变",
    0.92 <= m["one"]["s"] <= 1.08 and 0.92 <= m["one"]["cpu_ratio"] <= 1.10, m["one"])
chk("p0 两个物理核：墙上时间接近减半而处理器时间不变",
    1.55 <= m["two"]["s"] <= 2.05 and 0.90 <= m["two"]["cpu_ratio"] <= 1.30, m["two"])

# 第 1 步：两条线程绑在两个物理核上接近 2 倍，绑在同一个核的一对同胞上几乎没有收益
core, smt = run("p1", ["core"])[0], run("p1", ["smt"])[0]
chk("p1 切成两半的结果与串行一致", core["same"] == 1 and smt["same"] == 1 and core["hits"] == HITS)
chk("p1 两个物理核 1.60 到 2.00 倍", 1.60 <= core["speedup"] <= 2.00, core)
chk("p1 一对同胞 1.00 到 1.35 倍", 1.00 <= smt["speedup"] <= 1.35, smt)
chk("p1 两个物理核明显快过一对同胞", core["speedup"] / smt["speedup"] >= 1.35,
    (core["speedup"], smt["speedup"]))
# 粒度太小时固定开销反客为主：两万个样本的那一轮，两条线程比一条还慢
tiny = run("p1", ["core", "20000"])[0]
chk("p1 两万个样本时加速比不足 1", tiny["speedup"] < 1.0, tiny)
over = tiny["t2"] - tiny["t1"] / 2
chk("p1 固定开销为正且不超过 3 毫秒", 2e-5 <= over <= 3e-3, over)

# 第 2 步：加速比在 2 条线程处就几乎到顶，因为 4 个逻辑处理器只坐落在 2 个物理核上
scan = run("p2", ["free"])
tab = {r["p"]: r for r in scan if "p" in r}
chk("p2 八个线程数的结果一致", scan[0]["hits"] == HITS)
chk("p2 一到二：1.60 到 2.00 倍", 1.60 <= tab[2]["speedup"] <= 2.00, tab[2])
chk("p2 二到四的增益远小于一到二", tab[4]["speedup"] / tab[2]["speedup"] < 1.35
    and tab[2]["speedup"] / tab[1]["speedup"] > 1.6, (tab[2], tab[4]))
chk("p2 四条以后不再变快", 1.55 <= tab[8]["speedup"] <= 2.30, tab[8])
chk("p2 效率从 0.97 掉到 0.25 上下", tab[2]["eff"] >= 0.78 and tab[8]["eff"] <= 0.32, tab[8])

# 第 3 步：固定规模下实测加速比与阿姆达尔定律的预言逐行对照
strong = {}
for p, tol in (("2", 0.35), ("4", 0.25)):
    rows = strong[p] = [r for r in run("p3", ["strong", p]) if "f" in r]
    chk("p3 strong p=" + p + " 结果与串行一致", all(r["same"] == 1 and r["hits"] == HITS for r in rows))
    worst = max(abs(r["s"] - r["amdahl_s"]) for r in rows)
    chk("p3 strong p=%s 实测与定律（代入实测的并行段加速比）差在 %.2f 以内" % (p, tol),
        worst <= tol, worst)
    f50 = [r for r in rows if r["f"] == 0.5][0]
    chk("p3 strong p=" + p + " 串行段占一半时加速比不到 1.45", f50["s"] < 1.45, f50)
# 四条线程时直接代入 P 就离谱，因为这台机器给不出 4 倍
worst = max(abs(r["s"] - r["amdahl_p"]) for r in strong["4"])
chk("p3 strong p=4 时直接代入 P 至少差 1.0", worst >= 1.0, worst)

# 规模随线程数一起放大时，运行时间几乎不变，同样的串行比例给出的加速比也更高
weak = {r["p"]: r for r in run("p3", ["weak", "50"]) if "p" in r}
chk("p3 weak 各行结果自洽", all(r["same"] == 1 for r in weak.values()))
chk("p3 weak 两条线程时问题大了一半而运行时间几乎不变",
    weak[2]["tp"] / weak[1]["tp"] <= 1.30, (weak[1], weak[2]))
chk("p3 weak 四条线程的放大加速比 1.25 到 2.10", 1.25 <= weak[4]["s"] <= 2.10, weak[4])
chk("p3 weak 同样的串行比例下放大规模高于固定规模",
    weak[4]["s"] - max(r["s"] for r in strong["4"] if r["f"] == 0.5) >= 0.1, weak[4])

# 第 4 步：伪共享
gap = {r["gap"]: r for r in run("p4", ["gap"]) if "gap" in r}
chk("p4 同一个缓存行里的两个计数器慢 1.20 到 1.80 倍",
    1.20 <= gap[8]["ns"] / gap[64]["ns"] <= 1.80, gap)
chk("p4 行内三种距离的时间相同", max(gap[g]["ns"] for g in (8, 16, 32))
    / min(gap[g]["ns"] for g in (8, 16, 32)) <= 1.20, gap)
chk("p4 跨过 64 字节之后不再变化", 0.83 <= gap[64]["ns"] / gap[128]["ns"] <= 1.20, gap)
atom = {r["gap"]: r for r in run("p4", ["atomic"]) if "gap" in r}
chk("p4 原子读改写时至少差 2.0 倍", atom[32]["ns"] / atom[64]["ns"] >= 2.0, atom)
chk("p4 原子版跨行的每次耗时与 3.3.3 测得的 7 纳秒相符", 5 <= atom[64]["ns"] <= 14, atom)
acc = {r["acc"]: r for r in run("p4", ["acc"]) if "acc" in r}
chk("p4 部分和放在局部变量里：1.55 到 2.05 倍", 1.55 <= acc["local"]["s"] <= 2.05, acc)
chk("p4 放进共享数组里相隔一个缓存行：掉到 1.40 倍以下", acc["padded"]["s"] <= 1.40, acc)
chk("p4 放进相邻的两个元素：比串行还慢", acc["adjacent"]["s"] < 1.0, acc)
chk("p4 相邻比相隔一行慢 1.15 到 1.70 倍",
    1.15 <= acc["adjacent"]["ns"] / acc["padded"]["ns"] <= 1.70, acc)

# 第 5 步：哪些共享、哪些每线程一份，以及传参
sh = run("p5", ["share"])
chk("p5 全局变量四条线程改的是同一个", sh[0]["gvar"] == 106, sh[0])
chk("p5 线程存储期的变量主线程那一份没被改动", sh[0]["tvar_main"] == 7, sh[0])
rows = [r for r in sh if "id" in r]
chk("p5 全局变量与堆对象的地址四条线程相同",
    all(r["gvar_same"] == 1 and r["heap_same"] == 1 for r in rows), rows)
chk("p5 栈上变量两两不同，相隔默认栈加保护页的整数倍",
    len({r["local_off"] for r in rows}) == 4
    and all(abs(r["local_off"]) % 8392704 == 0 for r in rows), rows)
chk("p5 线程存储期的变量各一份，与线程指针的距离是同一个常数",
    all(r["tvar_off"] == rows[0]["tvar_off"] for r in rows)
    and [r["tvar"] for r in rows] == [7, 8, 9, 10], rows)
arg = run("p5", ["arg"])
chk("p5 传循环变量的地址：没有一条线程拿到自己的编号",
    arg[0]["correct"] == 0 and arg[0]["same"] == 1, arg[0])
chk("p5 三种正确做法都拿到 0 1 2 3",
    all(" ".join(l.split(":")[1].split()) == "0 1 2 3"
        for l in subprocess.run(["./p5", "arg"], capture_output=True, text=True,
                                check=True, timeout=60).stdout.strip().split("\n")[1:]), "")
esc = run("p5", ["escape"])[0]
chk("p5 栈帧被盖掉之后读到的不再是 42", esc["got"] != esc["want"], esc)

# C++ 的一版：同样的切分，同样的加速比
cp = run("cpp", ["2"])[0]
chk("cpp std::thread 的结果与 C 的一致", cp["same"] == 1 and cp["hits"] == HITS, cp)
chk("cpp std::thread 两条线程 1.60 到 2.05 倍", 1.60 <= cp["speedup"] <= 2.05, cp)

# 正文和幻灯片里的每一段代码，必须逐字出现在某个源文件中（单行示意除外）
srcs = [open(f, encoding="utf-8").read()
        for f in glob.glob("*.c") + glob.glob("*.h") + glob.glob("*.cpp")]
srcs += [re.sub(r"(\S)[ \t]+(//|/\*).*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    for blk in re.findall(r"```(?:c|cpp)\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
