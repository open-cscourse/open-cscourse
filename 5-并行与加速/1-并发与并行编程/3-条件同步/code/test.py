"""编译并测试各步的程序：python3 test.py

这台机器与别的任务共用，实测的时间随负载波动很大，所以这里把确定的结论（一个元素
都不丢、死锁确实发生、用 if 就出错、用 while 就不出错、信号量的计数之和回到容量）
钉成等值断言，时间与吞吐只做数量级上的区间检查。
会死锁的几步都由程序自己的看门狗在 1.5 秒无进展时报告并退出，测试不会真的挂住。
"""
import glob
import os
import re
import subprocess
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
built = set()


def run(step, args):
    if step not in built:
        subprocess.run(["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O2",
                        "-o", step, step + ".c", "-lpthread"], check=True)
        built.add(step)
    out = subprocess.run(["./" + step, *args], capture_output=True, text=True,
                         timeout=600, check=True).stdout.strip()
    return out


def check(step, args, want="", ranges=()):
    got = run(step, args)
    bad = [w for w in want.split() if w not in got.split()]
    vals = dict(t.split("=", 1) for t in got.split() if "=" in t)
    for key, lo, hi in ranges:
        v = vals.get(key)
        v = float(re.sub(r"[a-z]+$", "", v.split("/")[0])) if v is not None else None
        if v is None or not (lo <= v <= hi):
            bad.append("%s=%s 不在 [%s, %s]" % (key, vals.get(key), lo, hi))
    print(("PASS" if not bad else "FAIL"), step, *args, "" if not bad else
          "期望 %s；实得 %s" % (bad, got))
    return not bad


QUEUE = "got=4000 want=4000 sum=ok disorder=0"
ok = all([
    # 第 0 步：忙等是对的，代价是两条线程都满载，处理器时间约为墙上时间的两倍
    check("q0", [], QUEUE, [("waste", 0.03, 60), ("delay", 0.1, 20000)]),
    # 第 1 步：睡 0 微秒退回忙等；睡得越久，省下的处理器越多而唤醒越迟
    check("q1", ["0"], QUEUE, [("waste", 0.03, 60)]),
    check("q1", ["10"], QUEUE, [("waste", 0.001, 3), ("delay", 15, 4000)]),
    check("q1", ["100"], QUEUE, [("waste", 0.001, 3), ("delay", 60, 6000)]),
    # 睡 1 毫秒时处理器几乎不花，可是整件事慢了两倍以上
    check("q1", ["1000"], QUEUE, [("wall", 0.35, 30), ("waste", 0.001, 3),
                                  ("delay", 200, 16000)]),
    # 第 2 步：条件变量同时拿到了低处理器占用和低唤醒延迟
    check("q2", [], QUEUE, [("waste", 0.005, 5), ("delay", 2, 3000)]),
    # 检查与等待之间放掉锁，通知就会落进那道缝里，等待方再也醒不过来
    check("q2", ["lost"], "q2 broken=stuck"),
    check("q2", ["lostok"], "q2 correct=woke"),
    # 第 3 步：等待只检查一次条件时，被一起叫醒的人里后来者全部扑空
    check("q3", ["if"], "got=2000 requeue=0", [("underflow", 1000, 4000)]),
    check("q3", ["while"], "got=2000 underflow=0", [("requeue", 1000, 8000)]),
    # 八个消费者共用一个条件变量并 broadcast：绝大多数唤醒是白叫的
    check("q3", ["one"], "underflow=0", [("ratio", 0.5, 1.0)]),
    check("q3", ["two"], "underflow=0", [("ratio", 0.0, 0.3)]),
    # 第 4 步：信号量版结果相同，结束时 empty 与 fill 之和回到容量
    check("q4", [], QUEUE + " empty+fill=8", [("waste", 0.005, 5)]),
    # 第 5 步：五个人都先拿左手那把叉子，必定循环等待
    check("q5", ["naive"], "deadlock=yes", [("served", 0, 60)]),
    check("q5", ["naive", "1000", "0"], "deadlock=yes"),
    # 定序取锁与限制同时就餐人数都能解开，吞吐相当
    check("q5", ["order"], "deadlock=no served=5000",
          [("meals/s", 300, 40000), ("par", 0.05, 2.0)]),
    check("q5", ["limit"], "deadlock=no served=5000",
          [("meals/s", 300, 40000), ("par", 0.05, 2.0)]),
    # 第 5 步续：读优先饿死写者，写优先饿死读者，按到达次序排队则两边都有界
    check("q6", ["rp"], "", [("writes", 0, 200), ("reads", 300, 80000),
                             ("wwait", 0.1, 0.6)]),
    check("q6", ["wp"], "", [("reads", 0, 6000), ("writes", 100, 25000),
                             ("rwait", 0.02, 0.6)]),
    check("q6", ["fair"], "", [("reads", 50, 25000), ("writes", 10, 5000),
                               ("rwait", 0.0, 0.3), ("wwait", 0.0, 0.3)]),
    # 第 5 步续：以“计数清零”作放行条件的屏障，第一次复用就卡死
    check("q7", ["naive"], "stuck=yes", [("exits", 0, 8)]),
    check("q7", ["naive", "4", "1"], "stuck=no rounds=1"),
    # 每轮翻转一个标志就修好了，代价随线程数接近线性增长
    check("q7", ["sense", "2", "50000"], "stuck=no", [("per", 3, 1200)]),
    check("q7", ["sense", "4", "50000"], "stuck=no", [("per", 8, 2500)]),
    check("q7", ["sense", "8", "50000"], "stuck=no", [("per", 15, 5000)]),
    check("q7", ["posix", "4", "50000"], "stuck=no", [("per", 3, 2000)]),
    # 第 6 步：任务有 50 微秒正事时，线程池扩到逻辑处理器个数为止
    check("q8", ["1"], "executed=4000", [("tasks/s", 500, 26000)]),
    check("q8", ["2"], "executed=4000", [("tasks/s", 800, 50000)]),
    check("q8", ["4"], "executed=4000", [("tasks/s", 1000, 95000)]),
    check("q8", ["8"], "executed=4000", [("tasks/s", 1000, 95000)]),
    # 任务是空的时候，加线程反而更慢：瓶颈已经是那一把队列锁
    check("q8", ["1", "200000", "0"], "executed=200000",
          [("tasks/s", 0.1e6, 9e6)]),
    check("q8", ["8", "200000", "0"], "executed=200000",
          [("tasks/s", 3e3, 2.5e6)]),
])

# 正文和幻灯片里的每一段 C 代码，必须逐字出现在某个代码文件中（单行示意除外）
srcs = [open(f, encoding="utf-8").read() for f in sorted(glob.glob("*.c")) + ["sync.h"]]
# 幻灯片上的代码可以去掉行尾注释，所以也和去掉行尾注释的版本比较
srcs += [re.sub(r"(\S)[ \t]+//.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    for blk in re.findall(r"```c\n(.*?)\n```", open(md, encoding="utf-8").read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
