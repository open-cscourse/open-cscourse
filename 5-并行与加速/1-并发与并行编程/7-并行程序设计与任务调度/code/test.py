"""编译并运行本小节各步的测量：python3 test.py

这台机器是共用的，别的负载会让绝对时间整体变慢一两成，所以每个程序都把要比较的几种情形
交错着测、各自多轮取最快的一轮，断言也几乎只针对比值，不针对绝对时间。每次运行都带超时。
"""
import glob, os, re, subprocess, sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
CC = ["cc", "-std=c11", "-O2", "-Wall", "-Wextra", "-Werror", "-pthread"]
ok = True

SUM = "18093.924666344046"        # 积分值，与划分方式和线程数无关，各步必须逐位相同


def run(step, args=(), timeout=1200):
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


for s in ("t0", "t1", "t2", "t3", "t4"):
    subprocess.run(CC + ["-o", s, s + ".c", "-lm"], check=True)

# 第 0 步：静态划分。各条线程的忙闲差距很大，总加速比因此远低于本机给得出的 1.95
rows = run("t0")
chk("t0 积分值与定值一致", ("%.12f" % rows[0]["sum"]) == SUM, rows[0])
tab = {r["p"]: r for r in rows[1:]}
chk("t0 三种线程数的结果逐位相同", all(r["same"] == 1 for r in tab.values()), tab)
chk("t0 两条线程静态划分 1.15 到 1.50 倍", 1.15 <= tab[2]["speedup"] <= 1.50, tab[2])
chk("t0 两条线程里忙的那条是闲的那条的 2.5 倍以上",
    tab[2]["busy0"] / tab[2]["busy1"] >= 2.5, tab[2])
chk("t0 四条线程仍只有 1.30 到 1.70 倍", 1.30 <= tab[4]["speedup"] <= 1.70, tab[4])
chk("t0 四条线程的忙闲不均系数在 1.7 以上", tab[4]["imbal"] >= 1.7, tab[4])

# 第 1 步：细分任务放进一个共享队列。任务多起来之后负载均衡，加速比逼近本机的上限
rows = run("t1")
q = {(r["p"], r["m"]): r for r in rows[1:] if "m" in r}
chk("t1 各种任务数的结果逐位相同", all(r["same"] == 1 for r in q.values()))
chk("t1 两条线程两个任务与静态划分一样差", 1.15 <= q[(2, 2)]["speedup"] <= 1.50, q[(2, 2)])
chk("t1 两条线程 32 个任务达到 1.85 倍以上", q[(2, 32)]["speedup"] >= 1.85, q[(2, 32)])
chk("t1 两条线程 32 个任务的忙闲不均系数降到 1.05 以内",
    q[(2, 32)]["imbal"] <= 1.05, q[(2, 32)])
chk("t1 四条线程从 1.30 升到 2.05 以上",
    q[(4, 2)]["speedup"] <= 1.50 and q[(4, 512)]["speedup"] >= 2.05,
    (q[(4, 2)], q[(4, 512)]))
chk("t1 任务数多到 512 之后不再变快", q[(2, 512)]["speedup"] <= q[(2, 32)]["speedup"] * 1.05,
    (q[(2, 32)], q[(2, 512)]))
pop = {r["p"]: r["ns"] for r in rows if "ns" in r}
chk("t1 无争用时取一次任务 6 到 16 纳秒，与 5.1.2 测得的一次原子读改写相符",
    6 <= pop[1] <= 16, pop)
chk("t1 两条线程争用同一个计数器时贵 3 倍以上", pop[2] / pop[1] >= 3.0, pop)
chk("t1 四条线程时更贵", pop[4] > pop[2], pop)

# 第 2 步：各自一个双端队列，没活了去偷。均衡与共享队列一样好，偷的次数不多
rows = run("t2")
d = {(r["p"], r["m"]): r for r in rows[1:] if "m" in r}
chk("t2 结果逐位相同", all(r["same"] == 1 for r in d.values()))
chk("t2 两条线程 512 个任务 1.85 倍以上", d[(2, 512)]["speedup"] >= 1.85, d[(2, 512)])
chk("t2 四条线程 512 个任务 2.05 倍以上", d[(4, 512)]["speedup"] >= 2.05, d[(4, 512)])
chk("t2 忙闲不均系数在 1.05 以内",
    all(r["imbal"] <= 1.05 for r in d.values()), d)
chk("t2 偷的次数远少于任务数：512 个任务只偷几十到一百多次",
    20 <= d[(2, 512)]["steals"] <= 220 and d[(2, 512)]["steals"] < 512, d[(2, 512)])
chk("t2 一开始手里活多的那条线程一次也不用偷", d[(2, 512)]["stole0"] == 0, d[(2, 512)])
dpop = {r["p"]: r["ns"] for r in rows if "ns" in r}
chk("t2 自己的队列上取任务：一条线程与两条线程的开销几乎一样",
    dpop[2] / dpop[1] <= 1.3, dpop)
chk("t2 两条线程时比共享计数器便宜", dpop[2] < pop[2], (dpop, pop))

# 第 3 步：递归分治。粒度扫出一条 U 形曲线，两端分别坏在负载不均和框架开销上
rows = run("t3", ["2"])
g = [r for r in rows[1:] if "grain" in r]
chk("t3 各个粒度下的结果与串行逐位相同", all(r["same"] == 1 for r in g), g)
best = max(g, key=lambda r: r["speedup"])
chk("t3 最快的那一档在 1.90 倍以上", best["speedup"] >= 1.90, best)
chk("t3 最优粒度在 100 到 100000 个任务之间", 100 <= best["tasks"] <= 100000, best)
chk("t3 粒度最粗的那一档只有 1.15 到 1.50 倍", 1.15 <= g[0]["speedup"] <= 1.50, g[0])
chk("t3 粒度最细的那一档比最优档慢 1.10 倍以上",
    best["t"] * 1.10 <= g[-1]["t"], (best, g[-1]))
chk("t3 最细那一档的任务数超过一百万", g[-1]["tasks"] >= 1000000, g[-1])
over = 1e9 * 2 * (g[-1]["t"] - best["t"]) / (g[-1]["tasks"] - best["tasks"])
chk("t3 一次派生加汇合的开销在 20 到 120 纳秒之间", 20 <= over <= 120, over)
chk("t3 偷的次数始终只有几次到几十次", all(r["steals"] <= 60 for r in g), g)

# 第 4 步：工作量与深度。加速比的上界是 min(P, W/D)，实测落在布伦特给的区间里
rows = run("t4", ["2"])
k = {r["k"]: r for r in rows[1:] if "k" in r}
chk("t4 各个 k 下并行与串行的结果逐位相同", all(r["same"] == 1 for r in k.values()), k)
chk("t4 每一行都落在 max(W/P, D) 与 W/P + D 之间", all(r["in"] == 1 for r in k.values()), k)
chk("t4 深度等于工作量时两条线程一点也快不了", 0.90 <= k[1]["speedup"] <= 1.10, k[1])
chk("t4 两条链就拿到 1.90 倍以上", k[2]["speedup"] >= 1.90, k[2])
chk("t4 三条链反而掉回 1.40 到 1.60 倍，因为有一条线程要做两条链",
    1.40 <= k[3]["speedup"] <= 1.60, k[3])
chk("t4 链多到 16 条也还是 2 倍，上界由处理器数接手",
    1.90 <= k[16]["speedup"] <= 2.15, k[16])
chk("t4 工作量在各个 k 下相差不到 3%",
    max(r["w"] for r in k.values()) / min(r["w"] for r in k.values()) <= 1.03, k)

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
