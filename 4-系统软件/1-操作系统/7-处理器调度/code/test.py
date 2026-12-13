"""编译并测试各步的程序：python3 test.py

检查分两类。模拟器是确定性的，同一个种子在任何机器上给出同一组负载和同一组数字，
所以按等值检查；本机 Linux 的实测受机器与负载影响，只检查数量级与大小关系。
需要 CAP_SYS_NICE 的实时实验在普通用户下跳过，跳过时打印 SKIP 而不报错。
"""
import subprocess, os, sys, re, glob

os.chdir(os.path.dirname(os.path.abspath(__file__)))
CC = ["cc", "-std=gnu11", "-Wall", "-Wextra", "-Werror", "-O2"]
PROGS = {"sim": ["sim.c", "pol.c"], "lin": ["lin.c"], "rt": ["rt.c"], "mp": ["mp.c"]}
ok = True


def build():
    for p, srcs in PROGS.items():
        subprocess.run(CC + ["-o", p] + srcs + ["-lpthread"], check=True)


def run(argv, env=None, timeout=600):
    e = dict(os.environ)
    e.update(env or {})
    r = subprocess.run(argv, capture_output=True, text=True, timeout=timeout, check=True, env=e)
    out = [l for l in r.stdout.strip().split("\n") if not l.startswith("#")]
    return dict(kv.split("=", 1) for kv in out[-1].split())


def check(argv, want=None, rng=None, env=None, timeout=600):
    """want 里的键按字符串等值检查，rng 里的键检查落在闭区间内"""
    global ok
    out = run(argv, env, timeout)
    bad = []
    for k, v in (want or {}).items():
        if out.get(k) != str(v):
            bad.append(f"{k}={out.get(k)} 应为 {v}")
    for k, (lo, hi) in (rng or {}).items():
        x = float(out.get(k, "nan"))
        if not (lo <= x <= hi):
            bad.append(f"{k}={out.get(k)} 不在 [{lo}, {hi}]")
    tag = " ".join(argv[1:]) + ("" if not env else " " + str(env))
    print(("PASS" if not bad else "FAIL"), tag, "" if not bad else "; ".join(bad))
    if bad:
        ok = False
    return out


def sim(pol, wl, q="4000000", sw="1600", **kw):
    return check(["./sim", pol, wl, q, sw], **kw)


build()

# 第 0 步：先来先服务的护航效应。一个 100 毫秒的任务排在两个 10 毫秒的前面，
# 三个一起到达，平均周转 110 毫秒、平均等待 70 毫秒。
sim("fcfs", "convoy", want={"turn_ms": "110.00", "delay_ms": "70.003", "switches": "3",
                            "f0": "100.0", "f1": "110.0", "f2": "120.0"})
sim("fcfs", "mix", want={"n": "16", "turn_ms": "205.15", "first_ms": "167.99",
                         "switches": "16", "maxdelay_ms": "302.84"})

# 第 1 步：短作业优先把护航效应里的平均等待从 70 毫秒降到 10 毫秒；
# 但非抢占的它救不了已经开跑的长作业，抢占式的最短剩余时间优先才把周转减半，
# 代价是最坏一次等待从 44 毫秒涨到 407 毫秒。
sim("sjf", "convoy", want={"turn_ms": "50.00", "delay_ms": "10.003"})
sim("sjf", "mix", want={"turn_ms": "198.32"})
sim("srtf", "mix", want={"turn_ms": "96.06", "maxdelay_ms": "406.65"})
sim("rr", "mix", want={"turn_ms": "163.84", "maxdelay_ms": "44.04", "switches": "164"})

# 第 2 步：时间片轮转。四个等长任务时每个的等待恰好是 (n-1) 个时间片，
# 而切换次数与时间片成反比，两边此消彼长。
for q, mx, sw in (("500000", "1.51", 3200), ("1000000", "3.01", 1600),
                  ("4000000", "12.01", 400), ("50000000", "150.01", 32)):
    sim("rr", "equal", q, want={"maxdelay_ms": mx, "switches": str(sw)})

# 第 3 步：多级反馈队列在不预知长度的前提下逼近短作业优先：交互型任务的调度延迟
# 从轮转的 3.78 毫秒降到 0.897 毫秒。代价是能被钻空子：在时间片用完前让出一次的
# 任务永远留在最高级，三个活儿一样多的任务里它第一个做完。
sim("rr", "inter", want={"delay_ms": "5.260", "inter_ms": "3.780", "turn_ms": "311.56"})
sim("mlfq", "inter", want={"delay_ms": "3.233", "inter_ms": "0.897", "turn_ms": "269.15"})
sim("srtf", "inter", want={"inter_ms": "0.809", "turn_ms": "205.14"})
sim("mlfq", "game", want={"f0": "884.0", "f2": "340.0"})
sim("rr", "game", want={"f0": "888.7", "f2": "901.0"})
# 不定期把所有任务提回最高级，最坏一次等待从 53.9 毫秒涨到 96.0 毫秒
sim("mlfq", "mix", want={"maxdelay_ms": "53.86"})
sim("mlfq", "mix", want={"maxdelay_ms": "96.01"}, env={"BOOST_MS": "0"})

# 第 4 步：按份额分配。权重 1:2:4:8 的四个任务在一秒的窗口里，轮转给出 252:252:248:248，
# 彩票调度短期偏差一半以上，步幅与虚拟运行时间则落在 1% 以内。
sim("rr", "weight", want={"u0": "252.0", "u3": "248.0"}, env={"HORIZON_MS": "1000"})
sim("lottery", "weight", want={"u0": "104.0", "u3": "496.0"}, env={"HORIZON_MS": "1000"})
sim("stride", "weight", want={"u0": "68.0", "u1": "136.0", "u2": "267.7", "u3": "528.0",
                              "fair_lo": "0.990", "fair_hi": "1.020"}, env={"HORIZON_MS": "1000"})
sim("vrt", "weight", want={"u0": "68.0", "u3": "528.0"}, env={"HORIZON_MS": "1000"})
sim("eevdf", "weight", want={"u0": "68.0", "u3": "532.0"}, env={"HORIZON_MS": "1000"})
# 彩票调度的偏差随观察窗口变长而缩小，步幅调度一开始就准
sim("lottery", "weight", want={"fair_lo": "0.600", "fair_hi": "1.498"}, env={"HORIZON_MS": "100"})
sim("lottery", "weight", want={"fair_lo": "0.971", "fair_hi": "1.029"}, env={"HORIZON_MS": "10000"})
sim("stride", "weight", want={"fair_lo": "0.900", "fair_hi": "1.200"}, env={"HORIZON_MS": "100"})
# 同权重的四个任务，所有按份额分配的策略都分得一样多
for p in ("rr", "lottery", "stride", "vrt", "eevdf"):
    sim(p, "equal", want={"fair_lo": "1.000", "fair_hi": "1.000"})
# 虚拟运行时间把睡醒的任务抹平到当前虚拟时间，EEVDF 还它一个滞后，于是交互型任务更快被选中
sim("vrt", "inter", want={"inter_ms": "2.688"})
sim("eevdf", "inter", want={"inter_ms": "0.513", "turn_ms": "261.18"})

# 第 6 步：周期任务。利用率 0.958 超过单调速率的判据 0.780 但不超过 1，
# 于是单调速率错过 4 次截止时间而最早截止时间优先一次也不错过。
sim("rms", "rt", want={"late": "21"})
sim("edf", "rt", want={"late": "0"})
sim("rms", "rt", "4000000", "0", want={"late": "4"})
sim("edf", "rt", "4000000", "0", want={"late": "0"})
# 加一个只想抢处理器的后台任务：实时策略只给它剩下的 16 毫秒，
# 按份额分配的策略给它四分之一，于是周期任务错过上百次截止时间。
sim("rms", "rtbg", "4000000", "0", want={"late": "4", "u3": "16.0"}, env={"HORIZON_MS": "385"})
sim("edf", "rtbg", "4000000", "0", want={"late": "0", "u3": "16.0"}, env={"HORIZON_MS": "385"})
sim("rr", "rtbg", "4000000", "0", want={"late": "100", "u3": "138.0"}, env={"HORIZON_MS": "385"})
sim("eevdf", "rtbg", "4000000", "0", want={"late": "120", "u3": "96.0"}, env={"HORIZON_MS": "385"})

# 第 5 步：本机 Linux。权重表直接从内核的记账里读出来，应当与 sched_prio_to_weight
# 逐项相符（内核把它左移 10 位存放），SCHED_IDLE 的权重是 3。
check(["./lin", "weight"], want={"w0": "1048576", "w1": "839680", "w2": "670720",
                                 "w3": "538624", "w4": "433152", "w5": "343040",
                                 "w10": "112640", "w15": "36864", "widle": "3072"})
# 相邻两级 nice 的处理器份额之比接近 1.25，十级之差接近十倍
for d, lo, hi in ((1, 1.10, 1.40), (2, 1.40, 1.75), (5, 2.6, 3.5), (10, 7.0, 11.5)):
    check(["./lin", "nice", str(d), "1.5"], rng={"ratio": (lo, hi)})
# 同权重的任务分得一样多，而基础时间片不随可运行任务数变少，这是 EEVDF 与 CFS 的分界
for n in (2, 3, 4, 8):
    check(["./lin", "slice", str(n), "1.5"], rng={"spread": (1.0, 1.25), "slice_ms": (1.0, 12.0)})
# SCHED_IDLE 的权重只有 3，与普通任务抢同一个核时只拿到百分之一不到
check(["./lin", "idle", "0", "1.5"], want={"w_idle": "3072"}, rng={"ratio": (20, 2000)})

# 第 6 步的实测部分：优先级反转。普通用户用 SCHED_IDLE 当低优先级，临界区只要算
# 0.2 秒，高优先级的那条却被拖住一秒以上；打开优先级继承也没有变化，因为继承改的是
# prio，而普通任务的权重取自调度策略与 nice 值。
for pi in (0, 1):
    check(["./rt", "inv", str(pi)], want={"holder_prio": "120", "skipped": "0"},
          rng={"blocked_s": (0.5, 10.0), "cs_s": (0.5, 10.0)})
# 真正的实时策略要特权，拿不到就跳过
for argv, want, rng in (
        (["./rt", "fifo"], {"quantum_ms": "0.0"}, {"other_at_finish": (0.0, 0.05)}),
        (["./rt", "rr"], {"quantum_ms": "100.0"}, {"other_at_finish": (0.3, 0.7)}),
        (["./rt", "rtinv", "0"], {}, {"blocked_s": (0.5, 5.0)}),
        (["./rt", "rtinv", "1"], {"holder_prio": "96"}, {"blocked_s": (0.05, 0.45)})):
    out = run(argv)
    if out.get("skipped") == "1":
        print("SKIP", " ".join(argv[1:]), "需要 CAP_SYS_NICE，errno=" + out.get("errno", ""))
    else:
        check(argv, want, rng)

# 第 7 步：多处理器。换一个核这个动作本身比原地调用同一个系统调用贵得多，
# 搬过去之后第一圈还要重新把工作集装进缓存。
b = check(["./mp", "bounce", "16"], rng={"call_us": (0.2, 10.0), "move_us": (2.0, 100.0),
                                         "stay_ns": (0.5, 8.0), "ratio_other": (1.2, 12.0)})
if float(b["move_us"]) <= float(b["call_us"]):
    print("FAIL mp 换核不比原地贵", b["call_us"], b["move_us"]); ok = False
else:
    print("PASS mp 换核比原地调用贵", b["call_us"], b["move_us"])
check(["./mp", "bounce", "1024"], rng={"ratio_other": (1.0, 8.0)})
# 让内核自己安排时任务会被搬来搬去，绑死以后几乎不搬
p = check(["./mp", "place", "8", "2", "0.0002"], rng={"free_mig": (5, 100000), "pinned_mig": (0, 20)})
if int(p["free_mig"]) <= int(p["pinned_mig"]):
    print("FAIL mp 绑核以后迁移没有变少", p["free_mig"], p["pinned_mig"]); ok = False
else:
    print("PASS mp 绑核以后迁移变少", p["free_mig"], p["pinned_mig"])

# 正文和幻灯片里的每一段代码，必须逐字出现在某个代码文件中（单行示意除外）
srcs = [open(f).read() for f in glob.glob("*.c") + glob.glob("*.h")]
srcs += [re.sub(r"(\S)[ \t]+(//|/\*).*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    for lang, blk in re.findall(r"```(c|asm)\n(.*?)\n```", open(md).read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
