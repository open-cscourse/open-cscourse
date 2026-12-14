"""编译并测试本小节各步的程序：python3 test.py

多线程的测量天生有抖动，所以每项多跑几轮，断言的是各步之间的大小关系与不变量，
而不是某个具体的数字；正文引用的数字是同样这几条命令在空闲机器上跑出来的。
"""
import glob
import os
import re
import subprocess
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
CFLAGS = ["-std=gnu11", "-Wall", "-Wextra", "-Werror", "-O2"]
ok = True


def build(step):
    subprocess.run(["cc", *CFLAGS, "-o", step, step + ".c", "-lpthread"], check=True)


def run(step, *args, timeout=900):
    out = subprocess.run(["./" + step, *[str(a) for a in args]],
                         capture_output=True, text=True, check=True, timeout=timeout).stdout
    return dict(re.findall(r"([A-Za-z_/]+)=(-?[0-9.]+)", out))


def best(step, *args, key="Mops", rounds=3, how=max):
    rs = [run(step, *args) for _ in range(rounds)]
    return how(rs, key=lambda r: float(r[key]))


def check(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


for s in ["m0", "m1", "m2", "m3", "m4", "m5", "m6"]:
    build(s)

# 第 0 步：一条线程不会丢更新，多条线程会丢，而且丢掉的占比相当大
r1 = run("m0", 1, 1000000)
r4 = [run("m0", 4, 1000000) for _ in range(3)]
check("m0 单线程不丢", int(r1["lost"]) == 0, f"lost={r1['lost']}")
check("m0 四线程丢更新", min(int(r["lost"]) for r in r4) > 0,
      "lost_frac=" + ",".join(r["lost_frac"] for r in r4))

# 第 1 步：皮特森算法在本机上会破坏互斥，补上内存屏障之后不再破坏
v0 = [int(run("m1", "fence", 0, 2000000)["viol"]) for _ in range(3)]
v2 = [int(run("m1", "fence", 2, 2000000)["viol"]) for _ in range(3)]
check("m1 只有 volatile 时互斥被破坏", max(v0) > 0, f"viol={v0}")
check("m1 加内存屏障后不再破坏", max(v2) == 0, f"viol={v2}")
check("m1 不加 volatile 时停不下来",
      int(run("m1", "plain", 2000000)["finished"]) == 0)

# 第 2 步：自旋锁正确，但争用下吞吐不升反降
c = {n: best("m2", n, 200000) for n in (1, 2, 4)}
for n, r in c.items():
    check(f"m2 {n} 线程计数精确", int(r["sum"]) == int(r["ops"]), f"sum={r['sum']}")
check("m2 争用下吞吐下降", float(c[1]["Mops"]) > 3 * float(c[4]["Mops"]),
      " ".join(f"{n}:{c[n]['Mops']}Mops/{c[n]['cyc/op']}cyc" for n in c))

# 第 3 步：退避换来吞吐，排队锁换来公平
z = {k: best("m3", k, 4, 300) for k in ("tas", "ttas", "backoff", "ticket", "mcs")}
for k, r in z.items():
    check(f"m3 {k} 计数精确", int(r["sum"]) == int(r["ops"]))
check("m3 退避提高吞吐", float(z["backoff"]["Mops"]) > 2 * float(z["tas"]["Mops"]),
      " ".join(f"{k}:{z[k]['Mops']}Mops" for k in z))
check("m3 排队锁公平", min(float(z[k]["min/max"]) for k in ("ticket", "mcs")) > 0.9
      and max(float(z[k]["run"]) for k in ("ticket", "mcs")) < 1.1,
      " ".join(f"{k}:min/max={z[k]['min/max']},run={z[k]['run']}" for k in z))
check("m3 自旋锁不公平", max(float(z[k]["run"]) for k in ("tas", "ttas", "backoff")) > 1.5)
over = {k: best("m3", k, 8, 300) for k in ("tas", "ticket")}
check("m3 线程多于处理器时排队锁崩塌",
      float(over["ticket"]["Mops"]) * 10 < float(over["tas"]["Mops"]),
      f"tas={over['tas']['Mops']} ticket={over['ticket']['Mops']}")

# 第 4 步：自旋把等待时间全烧成处理器时间，睡眠只花掉一次睡醒的代价
w = {}
for us in (1, 5, 50, 200):
    for how in ("spin", "mutex"):
        w[how, us] = min((run("m4", "wait", how, us) for _ in range(3)),
                         key=lambda r: float(r["wait_cpu"]))
check("m4 自旋烧掉的处理器时间随临界区增长",
      float(w["spin", 200]["wait_cpu"]) > 100,
      " ".join(f"{us}us:{w['spin', us]['wait_cpu']}" for us in (1, 5, 50, 200)))
check("m4 睡眠烧掉的处理器时间基本不变",
      float(w["mutex", 200]["wait_cpu"]) < 20,
      " ".join(f"{us}us:{w['mutex', us]['wait_cpu']}" for us in (1, 5, 50, 200)))
check("m4 临界区短时自旋省处理器时间",
      float(w["spin", 1]["wait_cpu"]) < float(w["mutex", 1]["wait_cpu"]) * 1.3)
check("m4 临界区长时睡眠省处理器时间",
      float(w["mutex", 50]["wait_cpu"]) * 5 < float(w["spin", 50]["wait_cpu"]))
check("m4 自旋的墙上时间更短",
      float(w["spin", 50]["wait_wall"]) < float(w["mutex", 50]["wait_wall"]))

# 本机的互斥量是两段式的：无争用时一次内核也不进
f1 = run("m4", "futex", 1, 100000, 0)
f2 = [run("m4", "futex", 2, 1000, 10) for _ in range(3)]
check("m4 无争用时不进内核", int(f1["futex_calls"]) <= 4, f"futex={f1['futex_calls']}")
check("m4 有争用时才进内核", max(int(r["futex_calls"]) for r in f2) >= 20,
      "futex=" + ",".join(r["futex_calls"] for r in f2))

# 第 5 步：自适应自旋，以及用错锁的后果
m = {h: best("m5", "mix", h, 8, 300, key="Kops") for h in ("spin", "mutex", "adaptive")}
check("m5 线程多于处理器时睡眠远胜自旋",
      float(m["mutex"]["Kops"]) > 1.5 * float(m["spin"]["Kops"]),
      " ".join(f"{h}:{m[h]['Kops']}Kops" for h in m))
m2t = {h: best("m5", "mix", h, 2, 300, key="Kops") for h in ("spin", "mutex", "adaptive")}
check("m5 自适应自旋不差于纯睡眠",
      float(m2t["adaptive"]["Kops"]) > 0.95 * float(m2t["mutex"]["Kops"]),
      " ".join(f"{h}:{m2t[h]['Kops']}Kops" for h in m2t))
b = run("m5", "bug", "forget")
check("m5 忘记解锁后别人永远拿不到", int(b["timedout"]) == 1, f"rc={b['rc']}")
b = run("m5", "bug", "again")
check("m5 普通锁重复加锁会卡住", b["default"] == b["ETIMEDOUT"], f"rc={b['default']}")
check("m5 检错锁报 EDEADLK", b["errorcheck"] == b["EDEADLK"], f"rc={b['errorcheck']}")
check("m5 可重入锁允许重复加锁", int(b["recursive"]) == 0)
check("m5 反序取两把锁真的死锁", int(run("m5", "bug", "abba")["stuck"]) == 1)

# 第 6 步：锁粒度
g = {s: best("m6", s, 4, 300) for s in (1, 4, 16, 64)}
check("m6 分片锁提高吞吐", float(g[64]["Mops"]) > 3 * float(g[1]["Mops"]),
      " ".join(f"{s}片:{g[s]['Mops']}Mops" for s in g))
g1 = best("m6", 1, 1, 300)
check("m6 一把大锁下四线程不如单线程", float(g1["Mops"]) > float(g[1]["Mops"]),
      f"单线程={g1['Mops']} 四线程一把锁={g[1]['Mops']}")

# 正文和幻灯片里的每一段 C 代码，必须逐字出现在某个代码文件中
srcs = [open(f, encoding="utf-8").read() for f in glob.glob("*.c") + glob.glob("*.h")]
srcs += [re.sub(r"(\S)[ \t]+/\* .*\*/$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    for blk in re.findall(r"```c\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
