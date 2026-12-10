"""编译并测试各阶段的乱序核模拟器：python3 test.py

每个阶段都要满足：最终的寄存器、内存和完成的指令条数，与单周期参考机器 ref 逐字相同。
此外，周期数要与 model.py 里独立的计时模型恰好相等，并且各阶段之间的快慢关系要符合正文里的解释。
"""
import subprocess, os, sys, random, re, glob
from asm import *
from kernels import *
import model, ilp
os.chdir(os.path.dirname(os.path.abspath(__file__)))

STAGES = ["dual", "score", "rename", "rob", "ckpt", "exc", "lsq"]

def build(name, src=None, flags=()):
    subprocess.run(["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O1", *flags, "-o", f"./{name}",
                    f"{src or name}.c", "main.c"], check=True)

def run(exe, prog, data=None, trace=False):
    args = [f"./{exe}", *(["-t"] if trace else []), *[f"m{a}={v}" for a, v in (data or {}).items()],
            *[f"{i & 0xffffffff:08x}" for i in prog]]
    return subprocess.run(args, capture_output=True, text=True, check=True).stdout

def split(out):                      # 把最后一行拆成状态和周期数
    last = out.strip().split("\n")[-1].split()
    return " ".join(w for w in last if not w.startswith("cycles=")), int(last[-1].split("=")[1])

failed = 0
def report(ok, *what):
    global failed
    failed += not ok
    print("PASS" if ok else "FAIL", *what)
    return ok

def equal(stage, prog, data=None, name=""):
    """与参考机器比较最终状态，返回周期数。"""
    got, cyc = split(run(stage, prog, data))
    want, _ = split(run("ref", prog, data))
    report(got == want, stage, name, "" if got == want else f"\n  得到 {got}\n  期望 {want}")
    return cyc

for s in STAGES: build(s)
build("ref"); build("dual1", "dual", ["-DWIDTH=1"])

# ---------------------------------------------------------------------------
# 1. 指令级并行：贯穿各阶段的例子
cp, cpf = ilp.critical_path(KERNEL), ilp.critical_path(KERNEL, True)
report((cp, cpf) == (10, 22), "ilp.py", f"关键路径 {cp}，没有重命名时 {cpf}，理想 ILP {ilp.ilp(KERNEL):.2f}")

# 2. 每个阶段运行 KERNEL，结果与参考机器相同；周期数由快到慢应当单调变化
cyc = {"dual1": equal("dual1", KERNEL, KERNEL_DATA, "KERNEL")}
for s in STAGES: cyc[s] = equal(s, KERNEL, KERNEL_DATA, "KERNEL")
print("KERNEL 的周期数", cyc)
report(cyc["dual1"] > cyc["dual"] > cyc["score"] > cyc["rename"], "KERNEL", "双发射比单发射快，记分板更快，重命名最快")
report(cyc["score"] == cpf + 4, "KERNEL", f"没有重命名时，周期数恰好是含假依赖的关键路径 {cpf} 加首尾开销 4")
report(cyc["rename"] >= cp + 4, "KERNEL", f"有重命名时，周期数不小于真依赖的关键路径 {cp} 加首尾开销 4")
report(cyc["rob"] == cyc["rename"] + 1, "KERNEL", "重排序缓冲只多出最后一条指令的提交这一个周期")
report(cyc["dual1"] - cyc["rob"] >= 15, "KERNEL", "乱序核比顺序的单发射流水线少用至少 15 个周期")
report(len({cyc[s] for s in ("rob", "ckpt", "exc", "lsq")}) == 1, "KERNEL", "没有分支、异常和访存相关时，后四个阶段速度相同")

# 3. 周期数与独立的计时模型恰好相等：随机的直线程序，包含 lw 和 sw
def gen(rng, n, branches=True, nregs=7, trap=False):
    """随机程序：寄存器取 x1 到 x7，使相关频繁出现；访存只用 x0 作基址，访问 6 个字，使地址经常相同。"""
    prog = [addi(r, 0, rng.randint(-5, 9)) for r in range(1, nregs + 1)]
    r = lambda: rng.randint(0, nregs); w = lambda: rng.randint(1, nregs)
    for _ in range(n):
        k = rng.random()
        if k < 0.18: prog.append(add(w(), r(), r()))
        elif k < 0.25: prog.append(sub(w(), r(), r()))
        elif k < 0.45: prog.append(addi(w(), r(), rng.randint(-4, 4)))
        elif k < 0.6: prog.append(mul(w(), r(), r()))
        elif k < 0.75: prog.append(lw(w(), 4 * rng.randint(0, 5), 0))
        elif k < 0.9: prog.append(sw(r(), 4 * rng.randint(0, 5), 0))
        elif trap and k < 0.95: prog.append(rng.choice([0, ecall, csrrw(w(), 0x342, r())]))
        elif branches: prog.append(("b", rng.randint(1, 4), r(), r(), rng.random() < 0.3))
        else: prog.append(addi(w(), r(), 1))
    out = []
    for i, p in enumerate(prog):
        if isinstance(p, tuple):               # 分支只往前跳，最远跳到程序末尾，保证程序一定结束
            off = 4 * min(p[1], len(prog) - i)
            out.append(jal(0, off) if p[4] else beq(p[2], p[3], off))
        else: out.append(p)
    return out

bad = 0
for seed in range(200):
    rng = random.Random(seed)
    prog = gen(rng, rng.randint(8, 20), branches=False)
    modes = {"dual": "dual", "score": "score", "rename": "rename", "rob": "rob", "ckpt": "rob", "exc": "rob", "lsq": "lsq"}
    for s, m in modes.items():
        got, c = split(run(s, prog))
        want, _ = split(run("ref", prog))
        if got != want or c != model.cycles(prog, m):
            bad += 1
            if bad < 4: print("  不一致", s, seed, c, model.cycles(prog, m))
report(bad == 0, "model.py", "200 个随机直线程序：七个阶段的状态与参考机器相同，周期数与计时模型相同")

# 4. 带分支的随机程序（rename 不支持分支，除外），以及带异常的随机程序（只有 exc 与 lsq 支持）
bad = 0
for seed in range(200):
    rng = random.Random(1000 + seed)
    prog = gen(rng, rng.randint(10, 30))
    want, _ = split(run("ref", prog))
    for s in ("dual", "score", "rob", "ckpt", "exc", "lsq"):
        if split(run(s, prog))[0] != want:
            bad += 1
            if bad < 4: print("  不一致", s, seed)
report(bad == 0, "随机程序", "200 个带分支的程序：dual 到 lsq 的状态与参考机器相同")
bad = 0
for seed in range(200):
    rng = random.Random(2000 + seed)
    prog = with_handler(gen(rng, rng.randint(10, 30), trap=True))
    want, _ = split(run("ref", prog))
    for s in ("exc", "lsq"):
        if split(run(s, prog))[0] != want:
            bad += 1
            if bad < 4: print("  不一致", s, seed)
report(bad == 0, "随机程序", "200 个带异常的程序：exc 与 lsq 的状态与参考机器相同")

# 5. 固定的测试程序
for s in ("dual", "score", "rob", "ckpt", "exc", "lsq"): equal(s, SUM, name="SUM")
c = {s: equal(s, BRANCHY, BRANCHY_DATA, "BRANCHY") for s in ("dual", "score", "rob", "ckpt", "exc", "lsq")}
print("BRANCHY 的周期数", c)
report(c["ckpt"] < c["rob"] and c["ckpt"] == c["exc"] == c["lsq"], "BRANCHY", "在分支执行时恢复检查点，比等到分支提交时冲刷更快")
c = {s: equal(s, FORWARD, FORWARD_DATA, "FORWARD") for s in ("dual", "score", "rob", "ckpt", "exc", "lsq")}
print("FORWARD 的周期数", c)
report(c["lsq"] < c["exc"], "FORWARD", "store 队列前递之后，lw 不必再等 sw 提交")
report(equal("exc", TRAP, name="TRAP") > 0 and equal("lsq", TRAP, name="TRAP") > 0, "TRAP", "异常精确：mul 之后的非法指令与 ecall")
for s in ("exc", "lsq"):
    equal(s, TRAP_SKIP, name="TRAP_SKIP")
    report("M[600]" not in split(run(s, TRAP_SKIP))[0], s, "TRAP_SKIP", "处理程序跳过了非法指令后面的 sw，它绝不能改写内存")

# 6. 正文和幻灯片里的每一段代码，必须逐字出现在某个代码文件中（单行示意除外）
def strip(s):                      # 幻灯片上的代码可以去掉行尾注释
    return re.sub(r"(\S)[ \t]+(//|#).*$", r"\1", s, flags=re.M)
srcs = {"c": [open(f).read() for f in glob.glob("*.c") + glob.glob("*.h")],
        "python": [open(f).read() for f in glob.glob("*.py")]}
for k in srcs: srcs[k] += [strip(s) for s in srcs[k]]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md): continue
    for lang, blk in re.findall(r"```(c|python)\n(.*?)\n```", open(md).read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs[lang]):
            failed += 1
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(1 if failed else 0)
