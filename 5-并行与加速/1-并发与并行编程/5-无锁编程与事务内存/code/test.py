"""编译并测试本小节各步的程序：python3 test.py

多线程的测量天生有抖动，所以争用负载各跑几轮，断言的是各步之间的大小关系与不变量，
而不是某个具体的数字；正文引用的数字是同样这几条命令在空闲机器上跑出来的。
ABA 与硬件事务内存那几项是确定性的，直接断言结果。
"""
import glob
import os
import re
import subprocess
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
BASE = ["-std=gnu11", "-Wall", "-Wextra", "-Werror", "-O2"]
EXTRA = {"f2": ["-mcx16"], "f3": ["-mcx16"], "f5": ["-mrtm", "-mhle"]}
ok = True


def build(step):
    subprocess.run(["cc", *BASE, *EXTRA.get(step, []), "-o", step, step + ".c", "-lpthread"],
                   check=True)


def run(step, *args, timeout=600):
    out = subprocess.run(["./" + step, *[str(a) for a in args]],
                         capture_output=True, text=True, check=True, timeout=timeout).stdout
    return dict(re.findall(r"([A-Za-z_0-9/]+)=(-?[0-9.]+)", out))


def best(step, *args, key="Mops", rounds=3):
    return max((run(step, *args) for _ in range(rounds)), key=lambda r: float(r[key]))


def check(name, cond, detail=""):
    global ok
    if not cond:
        ok = False
    print(("PASS" if cond else "FAIL"), name, detail)


for s in ["f0", "f1", "f2", "f3", "f4", "f5"]:
    build(s)

# 第 0 步：锁版栈永远不坏，但持锁线程被抢占时后面的人要等掉一整个时间片
L4 = best("f0", 4, 4, 300)
L1 = best("f0", 8, 1, 300)
check("f0 锁版栈不丢结点", int(L4["nodes"]) == 4096 and int(L1["nodes"]) == 4096)
check("f0 线程多于处理器时绝大多数操作不等",
      float(L1["p999"]) < 1.0, f"p999={L1['p999']}us")
check("f0 线程多于处理器时最坏一次等掉一整个时间片",
      float(L1["max"]) > 50000, f"max={L1['max']}us，而 p999 只有 {L1['p999']}us")

# 第 1 步：比较并交换做出来的无锁栈，一条线程时正确，多条线程时结点会被弄丢
c1 = run("f1", 1, 4, 300)
c4 = [run("f1", 4, 4, 200) for _ in range(3)]
check("f1 单线程正确且不重试", int(c1["nodes"]) == 4096 and int(c1["retries"]) == 0,
      f"Mops={c1['Mops']}")
check("f1 多线程时重试", min(int(r["retries"]) for r in c4) > 0,
      "retries=" + ",".join(r["retries"] for r in c4))
check("f1 多线程时栈被改坏", max(int(r["nodes"]) for r in c4) != 4096,
      "nodes=" + ",".join(r["nodes"] for r in c4))

# 第 2 步：受控时序下 ABA 必然发生，带计数的指针把它堵上
for how in ("reuse", "defer"):
    a = run("f2", "aba", how)
    check(f"f2 {how} 的比较并交换误判", int(a["cas_won"]) == 1 and int(a["corrupt"]) == 1,
          f"same_addr={a['same_addr']} depth={a['depth']}")
a = run("f2", "aba", "tag")
check("f2 带计数的指针让它失败并重试",
      int(a["cas_won"]) == 0 and int(a["corrupt"]) == 0, f"depth={a['depth']}")

T4 = best("f2", "bench", 4, 4, 300)
T1 = best("f2", "bench", 8, 1, 300)
check("f2 带计数的无锁栈不丢结点",
      int(T4["nodes"]) == 4096 and int(T1["nodes"]) == 4096)
check("f2 线程多于处理器时无锁的吞吐胜过锁",
      float(T1["Mops"]) > 1.2 * float(L1["Mops"]),
      f"锁 {L1['Mops']}Mops，无锁 {T1['Mops']}Mops")
check("f2 线程多于处理器时无锁的最坏延迟也更小",
      float(T1["max"]) * 2 < float(L1["max"]),
      f"锁 max={L1['max']}us，无锁 max={T1['max']}us")
check("f2 处理器够用时无锁并不更快", float(T4["Mops"]) < float(L4["Mops"]),
      f"锁 {L4['Mops']}Mops，无锁 {T4['Mops']}Mops")

# 第 3 步：不回收就读到已释放的结点；两种安全回收各有各的代价
n = run("f3", "none", 4, 300, 0)
e = best("f3", "ebr", 4, 300, 0)
h = best("f3", "hp", 4, 300, 0)
check("f3 立刻释放会被读者看见", int(n["torn"]) > 0, f"torn={n['torn']}")
check("f3 两种安全回收都没有读到旧结点", int(e["torn"]) == 0 and int(h["torn"]) == 0)
check("f3 危险指针的滞留量远小于时代回收",
      int(h["stuck"]) * 10 < int(e["stuck"]), f"ebr stuck={e['stuck']}, hp stuck={h['stuck']}")
check("f3 危险指针换来的是吞吐下降", float(h["Mops"]) < 0.8 * float(e["Mops"]),
      f"ebr {e['Mops']}Mops，hp {h['Mops']}Mops")
es = run("f3", "ebr", 4, 300, 200)
hs = run("f3", "hp", 4, 300, 200)
check("f3 一个卡住的读者挡住时代回收，挡不住危险指针",
      int(es["blocked"]) > int(hs["blocked"]), f"ebr blocked={es['blocked']}, hp blocked={hs['blocked']}")

# 第 4 步：读多写少时读-复制-更新让读者几乎不花钱，代价是写者要等宽限期
rl = best("f4", "lock", 4, 300, key="reads")
rw = best("f4", "rwlock", 4, 300, key="reads")
rc = best("f4", "rcu", 4, 300, key="reads")
ng = run("f4", "nogp", 4, 300)
check("f4 RCU 的读者远多于锁版", float(rc["reads"]) > 1.5 * float(rl["reads"]),
      f"lock={rl['reads']} rwlock={rw['reads']} rcu={rc['reads']}")
check("f4 RCU 不会读到坏掉的版本", int(rc["torn"]) == 0 and int(rl["torn"]) == 0)
check("f4 省掉宽限期就会读到已释放的旧版本", int(ng["torn"]) > 0, f"torn={ng['torn']}")
check("f4 写者确实等了一个宽限期", float(rc["gp_us"]) > 0, f"gp={rc['gp_us']}us")
r8 = best("f4", "rcu", 8, 300, key="reads")
l8 = best("f4", "lock", 8, 300, key="reads")
check("f4 线程多于处理器时宽限期把写者拖垮",
      float(r8["reads"]) > 3 * float(l8["reads"]) and float(r8["writes"]) < 0.01 * float(l8["writes"]),
      f"rcu 读 {r8['reads']} 写 {r8['writes']} gp={r8['gp_us']}us，lock 读 {l8['reads']} 写 {l8['writes']}")

# 第 5 步：本机真有硬件事务内存，但它没有取代锁
p = run("f5", "probe")
check("f5 本机支持 RTM 且事务真的提交",
      int(p["cpuid7_rtm"]) == 1 and int(p["commits_a_tx"]) == 1)
cap = run("f5", "cap", timeout=900)
check("f5 写集合的上限在一级数据缓存的量级上",
      256 <= int(cap["never_lines"]) <= 768,
      f"never={cap['never_lines']} 条（{cap['never_bytes']} 字节），一级数据缓存 {cap['l1d_bytes']} 字节")
check("f5 没有碰过的页会把事务中止掉",
      int(cap["cold_pages_commits"]) == 0 and int(cap["warm_commits"]) > 190,
      f"cold={cap['cold_pages_commits']}/200 warm={cap['warm_commits']}/200")
el = run("f5", "elide")
check("f5 本机虽然报告支持 HLE，却一次也没有消除过锁",
      int(el["cpuid7_hle"]) == 1 and int(el["elided"]) == 0,
      f"elided={el['elided']} really_locked={el['really_locked']}")
dj_l = best("f5", "disjoint", "lock", 4, 300)
dj_h = best("f5", "disjoint", "htm", 4, 300)
sh_l = best("f5", "shared", "lock", 4, 300)
sh_h = best("f5", "shared", "htm", 4, 300)
check("f5 临界区不相交时事务把锁整段消掉",
      float(dj_h["Mops"]) > 3 * float(dj_l["Mops"]) and float(dj_h["commit_rate"]) > 0.9,
      f"锁 {dj_l['Mops']}Mops，事务 {dj_h['Mops']}Mops，提交率 {dj_h['commit_rate']}")
check("f5 真的有冲突时事务不如锁",
      float(sh_h["Mops"]) < float(sh_l["Mops"]) and float(sh_h["commit_rate"]) < 0.5,
      f"锁 {sh_l['Mops']}Mops，事务 {sh_h['Mops']}Mops，提交率 {sh_h['commit_rate']}")

# 正文和幻灯片里的每一段 C 代码，必须逐字出现在某个代码文件中（单行示意除外）
srcs = [open(f).read() for f in glob.glob("*.c") + glob.glob("*.h")]
srcs += [re.sub(r"(\S)[ \t]+/\*.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    for blk in re.findall(r"```c\n(.*?)\n```", open(md).read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
