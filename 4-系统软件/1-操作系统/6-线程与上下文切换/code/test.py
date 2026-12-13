"""编译并测试各步的程序：python3 test.py

实测量分两类。结构性的结论（共享什么、私有什么、切换次数、崩溃的后果）在任何一台
机器上都应当成立，按等值检查；时间与吞吐这类量受机器与负载影响，只检查数量级与大
小关系。所有会阻塞的实验都带超时，带噪声的测量在程序内部多轮取最小值。
"""
import subprocess, os, sys, re, glob

os.chdir(os.path.dirname(os.path.abspath(__file__)))
CC = ["cc", "-std=gnu11", "-Wall", "-Wextra", "-Werror", "-O2"]
PROGS = {
    "t0": ["t0.c"], "t1": ["t1.c", "sw.S"], "t2": ["t2.c", "co.c", "sw.S"],
    "t3": ["t3.c"], "t4": ["t4.c"], "t5": ["t5.c", "co.c", "sw.S"], "t6": ["t6.c"],
}
EXTRA = {"t4": ["-mxsave"]}
ok = True

def build():
    for p, srcs in PROGS.items():
        subprocess.run(CC + EXTRA.get(p, []) + ["-o", p] + srcs + ["-lpthread"], check=True)

def run(prog, args, timeout=300):
    r = subprocess.run([f"./{prog}", *args], capture_output=True, text=True,
                       timeout=timeout, check=True)
    return dict(kv.split("=", 1) for kv in r.stdout.strip().split())

def check(prog, args, want=None, rng=None, timeout=300):
    """want 里的键按字符串等值检查，rng 里的键检查落在闭区间内"""
    global ok
    out = run(prog, args, timeout)
    bad = []
    for k, v in (want or {}).items():
        if out.get(k) != str(v): bad.append(f"{k}={out.get(k)} 应为 {v}")
    for k, (lo, hi) in (rng or {}).items():
        x = float(out.get(k, "nan"))
        if not (lo <= x <= hi): bad.append(f"{k}={out.get(k)} 不在 [{lo}, {hi}]")
    print(("PASS" if not bad else "FAIL"), prog, *args, "" if not bad else "; ".join(bad))
    if bad: ok = False
    return out

build()

# 第 0 步：线程比进程便宜，共享与私有的界线
check("t0", ["create"], {"n": 200}, {"proc_us": (50, 5000), "thread_us": (5, 500),
                                     "ratio": (2, 60)})
# 默认栈 8 MiB 加一个保护页，地址空间每条涨 8196 KiB，常驻内存只涨十几 KiB
check("t0", ["mem"], {"threads": 101, "stack_kib": 8192, "vm_per_thread_kib": 8196},
      {"rss_per_thread_kib": (0, 200)})
# 子进程改全局变量父进程看不见，改共享内存才看得见；线程版直接读得到
check("t0", ["share"], {"thread_sum": 536346624, "proc_global_sum": 0,
                        "proc_shm_sum": 536346624})
# 进程号、全局变量、堆、工作目录、描述符共享，线程号、栈、errno 不共享
check("t0", ["state"], {"same_pid": 1, "same_tid": 0, "same_global": 1, "same_heap": 1,
                        "same_stack": 0, "same_errno": 0, "same_cwd": 1, "fd_usable": 1})

# 第 1 步：手写的切换只动 6 个被调用者保存寄存器加一个返回地址，共 56 字节
check("t1", ["self"], {"switches": 400000, "bytes": 56, "regs": 6}, {"cycles": (5, 60)})
# swapcontext 多做一次改信号掩码的系统调用，贵两个数量级
check("t1", ["ucontext"], None, {"cycles": (500, 20000)})
# 内核线程之间经管道往返，再贵一倍以上；跨进程还要多换一次页表
k = check("t1", ["kernel"], None, {"cycles": (2000, 60000)})
p = check("t1", ["proc"], None, {"cycles": (2000, 60000)})
print(("PASS" if float(p["cycles"]) >= float(k["cycles"]) else "FAIL"),
      "t1 跨进程不比同进程便宜", k["cycles"], p["cycles"])
if float(p["cycles"]) < float(k["cycles"]): ok = False

# 第 2 步：协作式调度器严格轮转，三条各推进同样多
check("t2", ["rr"], {"flows": 3, "switches": 600003, "total": 600000,
                     "c0": 200000, "c1": 200000, "c2": 200000}, {"ns_per_switch": (2, 200)})
check("t2", ["trace"], {"order": "ABCABCABCABC"})
# 守规矩的 300 毫秒里别人推进了几百万次，不让出的 300 毫秒里一次也没有
check("t2", ["hog"], {"rude_300ms": 0}, {"polite_300ms": (100000, 1e9)})

# 第 3 步：墙上时间不变而处理器时间随线程数增长
check("t3", ["par", "1"], None, {"wall_s": (0.35, 0.6), "cpu_per_wall": (0.8, 1.2)})
check("t3", ["par", "2"], None, {"wall_s": (0.35, 0.6), "cpu_per_wall": (1.5, 2.2)})
check("t3", ["par", "4"], None, {"wall_s": (0.35, 0.8), "cpu_per_wall": (1.8, 4.2)})
# 两个物理核比一个核的两条同胞快，但远达不到两倍
check("t3", ["smt"], None, {"ratio": (1.0, 2.2)})
# 可汇合的线程不汇合就留着整个栈，分离的线程退出就自己清理
check("t3", ["detach", "joinable"], {"live": 1, "vm_per_thread_kib": 8196,
                                     "join_detached_rc": 22, "einval": 22})
check("t3", ["detach", "detached"], {"live": 1}, {"vm_per_thread_kib": (0, 200)})
# 一条线程崩溃带走整个进程，多进程只死一个
check("t3", ["crash", "thread"], {"signaled": 1, "signo": 11, "survivors": 0})
check("t3", ["crash", "proc"], {"signaled": 0, "survivors": 3, "killed": 1})

# 第 4 步：每次管道往返恰好一次切换，纯计算的线程只被动切换
o = check("t4", ["counts"], {"roundtrips": 20000, "spin_vol": 0},
          {"spin_inv": (20, 2000), "slice_ms": (0.5, 50)})
tot = int(o["block_vol"]) + int(o["block_inv"])
print(("PASS" if abs(tot - 20000) <= 200 else "FAIL"), "t4 自愿与被动相加等于往返次数", tot)
if abs(tot - 20000) > 200: ok = False
# 浮点与向量的现场远大于整数那 56 个字节，存取一次也贵得多
check("t4", ["fpu"], {"int_bytes": 56}, {"enabled_bytes": (300, 4096),
                                         "save_restore_cycles": (30, 2000)})
# 工作集放得进一级缓存时，被切走一次就掉到二级缓存的延迟上
check("t4", ["cache", "16"], {"nodes": 256}, {"alone_ns": (1.0, 4.5),
                                              "switched_ns": (3.5, 12), "ratio": (1.4, 6)})
# 工作集本来就放不进一级缓存时，切换不再改变什么
check("t4", ["cache", "128"], {"nodes": 2048}, {"ratio": (0.8, 1.3)})
# 两边都已经在主存上时同样没有差别
check("t4", ["cache", "4096"], {"nodes": 65536}, {"alone_ns": (50, 300),
                                                  "ratio": (0.8, 1.3)})
# 共享地址空间的两个任务与同进程的两条线程一样贵，换页表才贵。三种造法交错着测，
# 机器上别的负载对三者影响相同，所以比较是可靠的
m = check("t4", ["mm"], None, {"thread_cycles": (2000, 60000), "vm_cycles": (2000, 60000),
                               "proc_cycles": (2000, 60000)}, timeout=900)
tc, vc, pc = (float(m[k]) for k in ("thread_cycles", "vm_cycles", "proc_cycles"))
same = abs(tc - vc) / tc < 0.3
costly = pc >= vc * 1.02
print(("PASS" if same and costly else "FAIL"), "t4 换地址空间才是贵的那一项", tc, vc, pc)
if not (same and costly): ok = False

# 第 5 步：多对一在一次阻塞系统调用上停住全体，一对一不会
check("t5", ["block", "user"], {"during": 0}, {"blocked_ms": (200, 1000),
                                               "after_50ms": (10000, 1e12)})
check("t5", ["block", "kernel"], None, {"blocked_ms": (200, 1000),
                                        "during": (1000, 1e12)})
# 多对一用不上第二个核
u = check("t5", ["par", "user"], {"flows": 4}, {"wall_ms": (50, 5000)})
v = check("t5", ["par", "kernel"], {"flows": 4}, {"wall_ms": (20, 5000)})
print(("PASS" if float(v["wall_ms"]) <= float(u["wall_ms"]) else "FAIL"),
      "t5 一对一不比多对一慢", u["wall_ms"], v["wall_ms"])
if float(v["wall_ms"]) > float(u["wall_ms"]): ok = False
# 克隆标志决定共享什么
check("t5", ["clone", "thread"], {"same_pid": 1, "tid_differs": 1, "parent_sees_write": 1,
                                  "fd_shared": 1, "tasks": 2})
check("t5", ["clone", "vm"], {"same_pid": 0, "parent_sees_write": 1, "fd_shared": 0,
                              "tasks": 1})
check("t5", ["clone", "fork"], {"same_pid": 0, "parent_sees_write": 0, "fd_shared": 0,
                                "tasks": 1})

# 第 6 步：吞吐在逻辑处理器个数处见顶，之后切换次数一路涨
pts = {n: check("t6", ["knee", str(n), "1024"], {"wss_kib": 1024},
                {"msteps_per_s": (1, 10000)}) for n in (1, 2, 4, 16)}
peak = float(pts[4]["msteps_per_s"])
grow = peak > float(pts[1]["msteps_per_s"])
drop = float(pts[16]["msteps_per_s"]) <= peak
more = int(pts[16]["switches"]) > int(pts[4]["switches"])
print(("PASS" if grow and drop and more else "FAIL"), "t6 吞吐在 4 条线程处见顶",
      pts[1]["msteps_per_s"], pts[4]["msteps_per_s"], pts[16]["msteps_per_s"])
if not (grow and drop and more): ok = False
# 栈的占用等于栈大小乘线程数，常驻内存则只有实际用到的那一两页
check("t6", ["stack", "500", "0"], {"made": 500, "live": 501, "stack_kib": 8192,
                                    "guard_kib": 4, "vm_per_thread_kib": 8196},
      {"rss_per_thread_kib": (0, 200)})
check("t6", ["stack", "500", "64"], {"made": 500, "stack_kib": 64,
                                     "vm_per_thread_kib": 68})

# 正文和幻灯片里的每一段代码，必须逐字出现在某个代码文件中（单行示意除外）
srcs = [open(f).read() for f in glob.glob("*.c") + glob.glob("*.h") + glob.glob("*.S")]
srcs += [re.sub(r"(\S)[ \t]+(//|/\*).*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    for lang, blk in re.findall(r"```(c|asm)\n(.*?)\n```", open(md).read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
