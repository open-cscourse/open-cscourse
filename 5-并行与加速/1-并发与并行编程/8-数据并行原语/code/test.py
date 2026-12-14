"""编译并运行本小节各步的测量：python3 test.py

这台机器是共用的，别的负载会让绝对时间整体慢一两成，所以每个程序都把要比较的几种情形
交错着测、各自多轮取最快的一轮，断言也几乎只针对比值，不针对绝对时间。每次运行都带超时。
"""
import glob, os, re, subprocess, sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
CC = ["cc", "-std=c11", "-O2", "-Wall", "-Wextra", "-Werror", "-pthread"]
ok = True


def run(step, args=(), timeout=1800):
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
                    d[k] = float(v) if ("." in v or "e" in v) else int(v)
                except ValueError:
                    d[k] = v
        rows.append(d)
    return rows


def chk(what, cond, detail=""):
    global ok
    print(("PASS" if cond else "FAIL"), what, "" if cond else detail)
    if not cond:
        ok = False


for s in ("m0", "m1", "m2", "m3", "m4"):
    subprocess.run(CC + ["-o", s, s + ".c", "-lm"], check=True)

# 第 0 步：映射。深度 O(1)，加速比贴着本机的拓扑上限，三条线程因为同胞现场反而掉下来
rows = run("m0")
chk("m0 结果与线程数逐位无关", rows[0]["same"] == 1, rows[0])
p = {r["p"]: r for r in rows[1:]}
chk("m0 一条线程每个元素 5.5 到 9 纳秒", 5.5 <= p[1]["ns"] <= 9.0, p[1])
chk("m0 两条线程 1.78 到 2.10 倍", 1.78 <= p[2]["speedup"] <= 2.10, p[2])
chk("m0 四条线程 1.95 到 2.35 倍", 1.95 <= p[4]["speedup"] <= 2.35, p[4])
chk("m0 三条线程反而低于两条，因为第三条落在同胞现场上",
    p[3]["speedup"] < p[2]["speedup"], (p[2], p[3]))

# 第 1 步：归约。线性累加卡在浮点加法的延迟上；树形归约深度低但一条线程上更慢
rows = run("m1")
h = rows[0]
chk("m1 线性累加得 15.4036827，与 2.1.2 在同一组数据上测得的一致",
    "%.7f" % h["lin"] == "15.4036827", h)
chk("m1 树形归约得 16.5196037", "%.7f" % h["tree"] == "16.5196037", h)
chk("m1 线性累加的相对误差约 6.8%", 6.0e-2 <= h["relerr_lin"] <= 7.5e-2, h)
chk("m1 树形归约的相对误差小到 1e-6 以下，比线性累加好四个数量级以上",
    h["relerr_tree"] <= 1e-6 and h["relerr_lin"] / h["relerr_tree"] >= 1e4, h)
chk("m1 树形归约的结果与线程数逐位无关", h["same"] == 1, h)
q = {r["p"]: r for r in rows[1:]}
ns = 1e9 * q[1]["lin"] / (1 << 23)
chk("m1 一条线程上每次加法 1.3 到 2.0 纳秒，即一次单精度加法的延迟", 1.3 <= ns <= 2.0, ns)
chk("m1 纯树形归约在一条线程上慢 1.8 到 3.0 倍", 1.8 <= q[1]["tree"] / q[1]["lin"] <= 3.0, q[1])
chk("m1 分段累加再按树合并：两条线程 1.70 到 2.10 倍",
    1.70 <= q[2]["su_lin"] <= 2.10, q[2])
chk("m1 分段累加再按树合并：四条线程 1.80 到 2.80 倍",
    1.80 <= q[4]["su_lin"] <= 2.80, q[4])
chk("m1 段内也用树形时四条线程超过本机 2.08 的上限，因为常在等访存与调用返回",
    2.15 <= q[4]["su_tree"] <= 3.3, q[4])

# 第 2 步：扫描。两趟算法的加法次数是串行的两倍，交叉点在五十万个元素上下
rows = run("m2")
f = rows[0]
chk("m2 开两条线程再汇合两次至少要几十微秒，机器上有别的负载时还会高出一两倍",
    60 <= f["fixed2"] <= 500, f)
chk("m2 开四条线程比开两条更贵，且在 1.5 到 3 倍之间",
    1.5 <= f["fixed4"] / f["fixed2"] <= 3.0, f)
ch = {r["n"]: r for r in rows[1:] if r.get("kind") == "chain"}
mu = {r["n"]: r for r in rows[1:] if r.get("kind") == "multi"}
chk("m2 两趟扫描的结果与串行逐位相同", all(r["same"] == 1 for r in mu.values()), mu)
big = [n for n in ch if n >= 262144]
chk("m2 上行用一个累加器时，一条线程的两趟版是串行的 1.85 到 2.20 倍",
    all(1.85 <= ch[n]["work"] <= 2.20 for n in big), [ch[n]["work"] for n in big])
chk("m2 上行换成八个累加器之后只比串行多一到四成",
    all(1.05 <= mu[n]["work"] <= 1.45 for n in big), [mu[n]["work"] for n in big])
chk("m2 六万五千个元素处四条线程还远不到 1 倍", mu[65536]["su4"] <= 0.55, mu[65536])
chk("m2 上行只用一个累加器时，两条线程在四百万个元素处仍不到 1 倍",
    ch[4194304]["su2"] < 1.0, ch[4194304])
chk("m2 五十万个元素上下四条线程在 1 附近越过串行",
    0.70 <= mu[524288]["su4"] <= 1.45
    and mu[1048576]["su4"] >= mu[65536]["su4"] * 2, (mu[65536], mu[524288], mu[1048576]))
chk("m2 八百四十万个元素处四条线程 1.2 倍以上", mu[8388608]["su4"] >= 1.2, mu[8388608])
chk("m2 两条线程要到八百四十万个元素才反超", mu[8388608]["su2"] >= 1.05
    and mu[262144]["su2"] < 1.0, (mu[262144], mu[8388608]))

# 第 3 步：聚集与散布。代价由访存的局部性与冲突决定，不由深度决定
rows = run("m3")
g = {r["gather"]: r for r in rows if "gather" in r}
chk("m3 顺序聚集每个元素 0.9 到 1.8 纳秒", 0.9 <= g["seq"]["ns1"] <= 1.8, g["seq"])
chk("m3 分块随机只比顺序贵一到五成",
    1.02 <= g["block"]["ns1"] / g["seq"]["ns1"] <= 1.5, (g["seq"], g["block"]))
chk("m3 完全随机比顺序贵 8 倍以上",
    g["rand"]["ns1"] / g["seq"]["ns1"] >= 8.0, (g["seq"], g["rand"]))
chk("m3 聚集本身并行得很好，两条线程 1.6 倍以上",
    all(r["su2"] >= 1.6 for r in g.values()), g)
sc = {r["scatter"]: r for r in rows if "scatter" in r}
chk("m3 三种办法的直方图结果都与参照值一致", all(r["ok"] == 1 for r in sc.values()), sc)
chk("m3 原子加一条线程每个元素 3.5 到 13 纳秒", 3.5 <= sc["atomic"]["ns1"] <= 13.0, sc["atomic"])
chk("m3 原子加线程越多越慢", sc["atomic"]["ns4"] / sc["atomic"]["ns1"] >= 1.4, sc["atomic"])
chk("m3 私有副本比原子加便宜 6 倍以上",
    sc["atomic"]["ns1"] / sc["private"]["ns1"] >= 6.0, (sc["atomic"], sc["private"]))
chk("m3 下标排好序后的分段归约不比私有副本贵",
    sc["segment"]["ns1"] <= sc["private"]["ns1"] * 1.1, (sc["private"], sc["segment"]))

# 第 4 步：用原语拼出紧致化。一条线程上必然更慢，两条线程就反超手写循环
rows = run("m4")
h = rows[0]
chk("m4 原语版的输出与手写循环逐位相同", h["same"] == 1, h)
chk("m4 手写一重循环每个元素 4.0 到 8.0 纳秒", 4.0 <= h["ns"] <= 8.0, h)
c = {(r["kind"], r["p"]): r for r in rows[1:]}
chk("m4 三趟原语版一条线程慢 1.20 到 1.75 倍",
    1.20 <= c[("three", 1)]["ratio"] <= 1.75, c[("three", 1)])
chk("m4 三趟原语版两条线程就反超手写循环", c[("three", 2)]["ratio"] < 1.0, c[("three", 2)])
chk("m4 三趟原语版四条线程 0.50 到 0.88 倍",
    0.50 <= c[("three", 4)]["ratio"] <= 0.88, c[("three", 4)])
chk("m4 融合扫描与散布之后每一档都更快",
    all(c[("fused", k)]["ratio"] < c[("three", k)]["ratio"] for k in (1, 2, 4)), c)
chk("m4 融合版四条线程 0.42 到 0.76 倍",
    0.42 <= c[("fused", 4)]["ratio"] <= 0.76, c[("fused", 4)])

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
