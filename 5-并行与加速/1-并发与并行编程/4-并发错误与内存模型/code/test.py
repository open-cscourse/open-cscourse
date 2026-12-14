"""编译并测试各步的程序：python3 test.py

并发错误的发作频率随机，所以这里只把确定的结论钉成等值断言：一条线程时结果唯一、
死锁确实发生、四种修法都跑得完而且账面平、等待图在死锁形成时报出环、互相谦让时
进展恰好为零、普通变量发布的数据读到的是旧值。次数与时间只做区间检查。
会死锁和会活锁的几步都由程序自己的看门狗在 1.5 秒无进展时报告并退出，测试不会挂住。
重排那一类实验跑足够多轮，只断言“出现过”。
"""
import glob
import os
import re
import subprocess
import sys

os.chdir(os.path.dirname(os.path.abspath(__file__)))
CC = ["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O2"]
built = set()


def build(step, extra=(), out=None):
    exe = out or step
    if exe in built:
        return exe
    subprocess.run(CC + list(extra) + ["-o", exe, step + ".c", "-lpthread"], check=True)
    built.add(exe)
    return exe


def run(step, args, env=None):
    exe = build(step)
    e = dict(os.environ, **(env or {}))
    return subprocess.run(["./" + exe, *args], capture_output=True, text=True,
                          timeout=600, check=True, env=e).stdout.strip()


def check(step, args, want="", ranges=()):
    got = run(step, args)
    bad = [w for w in want.split() if w not in got.split()]
    vals = dict(t.split("=", 1) for t in got.split() if "=" in t)
    for key, lo, hi in ranges:
        v = vals.get(key)
        v = float(re.sub(r"[a-z%]+$", "", v)) if v is not None else None
        if v is None or not (lo <= v <= hi):
            bad.append("%s=%s 不在 [%s, %s]" % (key, vals.get(key), lo, hi))
    print(("PASS" if not bad else "FAIL"), step, *args,
          "" if not bad else "期望 %s；实得 %s" % (bad, got))
    return not bad


ok = []
# 第 0 步：不加锁的转账。一条线程时结果唯一；线程一多，同样的输入就跑出几十种结果
ok.append(check("b0", ["1", "20000", "100"], "distinct=1 correct=100 low=0 high=0"))
# 把每条线程的转账次数压到 100 笔，一百次试验几乎每次都全对，压力测试就此放行
ok.append(check("b0", ["2", "100", "100"], "", [("distinct", 1, 4), ("correct", 95, 100)]))
ok.append(check("b0", ["2", "20000", "100"], "", [("distinct", 5, 100), ("correct", 0, 70)]))
ok.append(check("b0", ["4", "20000", "100"], "", [("distinct", 20, 100), ("correct", 0, 60)]))
# 每笔转账多写一行日志，错误反而更密：标准输入输出的流锁改变了交错，也慢了几十倍
ok.append(check("b0", ["4", "20000", "100", "log"], "", [("correct", 0, 20), ("secs", 1.0, 60)]))

# 第 1 步：两把锁、两个相反的次序。撑开窗口就一轮也走不完，不撑开也走不了几轮
ok.append(check("b1", ["100000", "1000"], "rounds=0 stuck=yes holding=2"))
ok.append(check("b1", ["100000", "0"], "stuck=yes holding=2", [("rounds", 0, 20000)]))

# 第 2 步：四个必要条件逐条拿掉，四种修法都跑得完，账面都是平的
ok.append(check("b2", ["naive", "200000"], "stuck=yes sum=ok", [("rounds", 0, 20000)]))
ok.append(check("b2", ["order", "200000"], "rounds=400000 stuck=no sum=ok retries=0",
                [("rate", 5e5, 5e7)]))
ok.append(check("b2", ["atonce", "200000"], "rounds=400000 stuck=no sum=ok retries=0",
                [("rate", 3e5, 5e7)]))
ok.append(check("b2", ["backoff", "200000"], "rounds=400000 stuck=no sum=ok",
                [("retries", 1, 1e6), ("rate", 5e5, 1e8)]))
ok.append(check("b2", ["shared", "200000"], "rounds=400000 stuck=no sum=ok retries=0",
                [("rate", 1e6, 1e8)]))

# 第 3 步：等待图在死锁形成的那一刻报出环，用时远小于看门狗的 1.5 秒
ok.append(check("b3", ["wait", "200000"], "stuck=yes", [("at", 0, 1e6), ("secs", 0, 0.5)]))
# 锁序图更狠：两条线程先后运行、一次死锁也没发生，它照样报出 lock0 和 lock1 的环
ok.append(check("b3", ["order", "200000"],
                "rounds=400000 stuck=no cycle=lock1->lock0->lock1", [("at", 0, 1e6)]))
# 检测之后回滚重来，全部 40 万轮都能跑完
ok.append(check("b3", ["recover", "200000"], "rounds=400000 stuck=no",
                [("recovered", 1, 1e7)]))

# 第 4 步：互相谦让时进展恰好为零，每一次尝试都以谦让告终
ok.append(check("b4", ["livelock", "200000"], "progress=0 yields=400000 stuck=no"))
ok.append(check("b4", ["polite", "200000"], "stuck=no", [("progress", 1, 400000)]))
# 自旋锁的总次数大致均匀，尾部却很难看：有线程眼看着锁被交出去成千上万次
ok.append(check("b4", ["starve", "1000"], "", [("total", 1e5, 1e8), ("worstgap", 1000, 1e8)]))

# 第 5 步：两边都读到旧值这件事只断言“出现过”，不断言每轮都出现
ok.append(check("b5", ["sb", "400000"], "iters=400000", [("both_zero", 1, 400000)]))
# 普通变量发布：等待被编译器整个删掉，读到的是写入之前的旧值
ok.append(check("b5", ["plain"], "spun=0 got=0 stuck=no"))
for m in ("vol", "barrier", "atomic"):
    ok.append(check("b5", [m], "got=42 stuck=no", [("spun", 1e6, 1e12)]))
# 无争用时原子操作比普通读改写贵几倍，加锁又比原子操作贵一些
ok.append(check("b5", ["cost", "20000000"], "",
                [("plain", 0.5, 20), ("relaxed", 2, 60), ("seqcst", 2, 60), ("mutex", 3, 200)]))

# 线程消毒器：装得上，而且在压力测试跑一百次都不出错的那个配置上一次就报出竞争
tsan = build("b0", ["-g", "-fsanitize=thread"], out="b0t")
p = subprocess.run(["./" + tsan, "2", "100", "1"], capture_output=True, text=True,
                   timeout=600, env=dict(os.environ, TSAN_OPTIONS="exitcode=0"))
hit = ("ThreadSanitizer: data race" in p.stderr and "in transfer" in p.stderr
       and "b0.c:13" in p.stderr)
print(("PASS" if hit else "FAIL"), "tsan b0 2 100 1",
      "" if hit else "消毒器没有报出 transfer 里的竞争：" + p.stderr[:400])
ok.append(hit)

# 同一段代码换三种内存序，x86-64 上生成的指令差别只在编译器那一侧
asm = subprocess.run(CC[:-1] + ["-O2", "-S", "-o", "-", "b5.c"], capture_output=True,
                     text=True, check=True).stdout


def body(fn):
    m = re.search(r"^%s:\n(.*?)\n\s*ret" % fn, asm, re.S | re.M)
    return [l.strip() for l in m.group(1).split("\n")
            if l.strip() and not l.strip().startswith((".", "#"))] if m else []


rel, rls, sq = body("publish_relaxed"), body("publish_release"), body("publish_seqcst")
good = (len(rel) == 2 and len(rls) == 3                    # 宽松序下 payload=1 是死存储
        and rel[0] == rls[1] and "movl" in rel[0]          # 旗子的那一条写指令完全相同
        and any("xchg" in l for l in sq)                   # 只有顺序一致序换成了 xchg
        and asm.count("lock addq\t$1, acounter(%rip)") == 2)   # 两种自增同一条指令
print(("PASS" if good else "FAIL"), "codegen b5.c",
      "" if good else "期望宽松序 2 条、释放序 3 条、顺序一致序用 xchg；实得 %s / %s / %s"
      % (rel, rls, sq))
ok.append(good)

# 正文和幻灯片里的每一段 C 代码，必须逐字出现在某个代码文件中
srcs = [open(f).read() for f in glob.glob("*.c") + glob.glob("*.h")]
srcs += [re.sub(r"(\S)[ \t]+//.*$", r"\1", s, flags=re.M) for s in srcs]
srcs += [re.sub(r"(\S)[ \t]+/\*.*\*/$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    for blk in re.findall(r"```c\n(.*?)\n```", open(md).read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok.append(False)
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if all(ok) else 1)
