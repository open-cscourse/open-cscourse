"""编译并测试各阶段的流水线模拟器：python3 test.py

每个阶段都要满足三条：最终的寄存器和内存与单周期处理器逐字相同；完成的指令条数正确；
周期数与一个独立的计时模型给出的结果恰好相等（多一个周期结果不变，少一个周期还差一条指令）。
"""
import subprocess, os, sys
from asm import *
os.chdir(os.path.dirname(os.path.abspath(__file__)))

def build(name, src=None):
    subprocess.run(["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O1", "-o", f"./{name}",
                    f"{src or name}.c", "main.c"], check=True)

def run(exe, cycles, prog):
    args = [f"./{exe}", str(cycles), *[f"{i & 0xffffffff:08x}" for i in prog]]
    return subprocess.run(args, capture_output=True, text=True, check=True).stdout.split()

def state(out):                     # 去掉 PC 和统计量，只留下寄存器与内存
    return sorted(w for w in out if not w.startswith(("pc=", "retired=")))

def retired(out):
    return int(next(w for w in out if w.startswith("retired=")).split("=")[1])

# ---------------------------------------------------------------------------
# 一个只有指令语义的参考解释器，给出程序实际执行的指令序列，供计时模型使用。
# delay=2 表示分支的两个后继位置总会被执行（用来模拟没有冲刷机制的流水线）。
def trace(prog, steps=None, delay=0):
    regs, mem, csr = [0] * 32, {}, {0x305: 0, 0x341: 0, 0x342: 0}
    pc, out, pend = 0, [], None
    def trap(cause):
        nonlocal pc
        csr[0x341], csr[0x342], pc = pc, cause, csr[0x305]
    while (len(out) < steps) if steps else (pc // 4 < len(prog) or pend):
        w = prog[pc // 4] if pc // 4 < len(prog) else 0
        op, rd, rs1, rs2 = w & 0x7f, w >> 7 & 31, w >> 15 & 31, w >> 20 & 31
        f3, imm_i = w >> 12 & 7, ((w >> 20) ^ 0x800) - 0x800
        nxt, taken, e = pc + 4, False, dict(rd=rd, src=[])
        if op == 0x33:
            e.update(kind="alu", src=[rs1, rs2])
            regs[rd] = (regs[rs1] + (-regs[rs2] if w >> 30 & 1 else regs[rs2])) & 0xffffffff if rd else 0
        elif op == 0x13:
            e.update(kind="alu", src=[rs1]); regs[rd] = (regs[rs1] + imm_i) & 0xffffffff if rd else 0
        elif op == 0x03:
            e.update(kind="load", src=[rs1])
            if rd: regs[rd] = mem.get((regs[rs1] + imm_i) & 0xffffffff, 0)
        elif op == 0x23:
            imm = ((w >> 25 << 5 | w >> 7 & 31) ^ 0x800) - 0x800
            e.update(kind="store", src=[rs1, rs2], rd=0); mem[(regs[rs1] + imm) & 0xffffffff] = regs[rs2]
        elif op == 0x63:
            imm = ((w >> 31 << 12 | (w >> 7 & 1) << 11 | (w >> 25 & 63) << 5 | (w >> 8 & 15) << 1) ^ 0x1000) - 0x1000
            e.update(kind="branch", src=[rs1, rs2], rd=0)
            if regs[rs1] == regs[rs2]: taken, nxt = True, pc + imm
        elif op == 0x6f:
            imm = ((w >> 31 << 20 | (w >> 12 & 255) << 12 | (w >> 20 & 1) << 11 | (w >> 21 & 1023) << 1) ^ 0x100000) - 0x100000
            e.update(kind="jal"); taken, nxt = True, pc + imm
            if rd: regs[rd] = pc + 4
        elif op == 0x73 and w == 0x73:
            e.update(kind="trap", rd=0); trap(11); nxt = pc
        elif op == 0x73 and w == 0x30200073:
            e.update(kind="mret", rd=0); nxt = csr[0x341]
        elif op == 0x73 and f3 == 1 and (w >> 20) in csr:
            e.update(kind="csrrw", src=[rs1]); old = csr[w >> 20]; csr[w >> 20] = regs[rs1]
            if rd: regs[rd] = old
        else:
            e.update(kind="trap", rd=0); trap(2); nxt = pc
        regs[0] = 0
        e["taken"] = taken
        out.append(e)
        if pend:
            pend[1] -= 1
            if pend[1] == 0: nxt, pend = pend[0], None
        if taken and delay:
            if delay > 0 and pend is None: pend = [nxt, delay]; nxt = pc + 4
        pc = nxt
    return out

# 独立的计时模型：给出第 i 条指令进入 EX 级的周期 e[i]，最后一条指令在 e 之后第 2 个周期写回。
# 周期从 1 开始数，第一条指令在第 1 个周期取指，因此 e[0] = 3。
def cycles(tr, stall=False, loaduse=False, flush=False, exc=False):
    e, last = [], {}
    for i, t in enumerate(tr):
        lo = e[-1] + 1 if e else 3
        for r in t["src"]:
            if r and r in last:
                p = last[r]
                if stall: lo = max(lo, e[p] + 3)                       # 等写回完成
                elif loaduse and tr[p]["kind"] == "load": lo = max(lo, e[p] + 2)
        if i and flush and tr[i - 1]["taken"]: lo = max(lo, e[-1] + 3)   # 冲刷两条指令
        if i and exc and tr[i - 1]["kind"] in ("trap", "mret"): lo = max(lo, e[-1] + 5)
        if i and exc and t["kind"] == "csrrw": lo = max(lo, e[-1] + 4)   # 等流水线排空
        e.append(lo)
        if t["rd"] and t["kind"] not in ("store", "branch"): last[t["rd"]] = i
    return e[-1] + 2

def check(stage, prog, steps=None, single="single", delay=0, name="", **mode):
    """在 stage 上运行 prog，与单周期处理器运行同一个程序的结果比较，并检查周期数。"""
    tr = trace(prog, steps, delay)
    n = sum(t["kind"] != "trap" for t in tr)
    C = cycles(tr, **mode)
    ref = state(run(single, len(tr), prog))
    got, short, long_ = run(stage, C, prog), run(stage, C - 1, prog), run(stage, C + 5, prog)
    ok = state(got) == ref and retired(got) == n and retired(short) == n - 1 and state(long_) == ref
    print("PASS" if ok else "FAIL", stage, name, f"{C} 个周期完成 {n} 条指令",
          "" if ok else f"\n  得到 {got}\n  期望 {ref} retired={n}")
    return ok, C, n

def wrong(stage, prog, steps, name, expect):
    """没有相应机制时结果必须出错，并且出错的结果正是正文里展示的那一个。
    运行的周期数与指令都正确执行时相同：条数加 4 个周期的流水线填充。"""
    got = run(stage, steps + 4, prog)
    ok = " ".join(state(got)) == expect
    print("PASS" if ok else "FAIL", stage, name, "（预期出错）", got if not ok else "")
    return ok

# ---------------------------------------------------------------------------
NOP = addi(0, 0, 0)
# 求 10+9+...+1，结果存到地址 512
SUM = [addi(1, 0, 0), addi(2, 0, 10),
       add(1, 1, 2), addi(2, 2, -1), beq(2, 0, 8), beq(0, 0, -12),
       sw(1, 512, 0), lw(3, 512, 0)]
# 理想流水线用：数据相关的两条指令之间至少隔两条，分支后面补两个 nop
SUM_NOP = [addi(1, 0, 0), addi(2, 0, 10), NOP, NOP,
           add(1, 1, 2), addi(2, 2, -1), NOP, NOP,
           beq(2, 0, 24), NOP, NOP, beq(0, 0, -28), NOP, NOP,
           sw(1, 512, 0), lw(3, 512, 0)]
# 只在分支后面补两个 nop，数据相关留给硬件处理
SUM_B = [addi(1, 0, 0), addi(2, 0, 10),
         add(1, 1, 2), addi(2, 2, -1), beq(2, 0, 24), NOP, NOP, beq(0, 0, -20), NOP, NOP,
         sw(1, 512, 0), lw(3, 512, 0)]
RAW = [addi(1, 0, 5), addi(2, 1, 1), add(3, 1, 2), sw(3, 512, 0)]          # 连续的数据相关
LU = [addi(1, 0, 7), sw(1, 512, 0), lw(2, 512, 0), add(3, 2, 2), sw(3, 516, 0)]  # lw 后紧跟使用
CALL = [addi(5, 0, 3), jal(1, 12), addi(6, 0, 99), addi(6, 0, 98),
        add(7, 5, 5), sub(8, 0, 5), jal(0, -12)]
# 与单周期第 8 步相同的异常测试：设置 mtvec=64；ecall 进入处理程序，处理程序把 mepc 加 4 后 mret；
# 回来后执行一条非法指令（全 0），处理程序再次跳过它。
TRAP = [addi(5, 0, 64), csrrw(0, 0x305, 5), ecall, addi(10, 0, 1), 0, addi(11, 0, 2)] + [0] * 10 + \
       [addi(20, 20, 1), csrrw(6, 0x341, 0), addi(6, 6, 4), csrrw(0, 0x341, 6), mret]
TRAP_STEPS = 16
# 非法指令的后面紧跟一条 sw：它在异常指令之后，绝不能写进内存，所以最终 M[600] 必须是 0
TRAP2 = [addi(5, 0, 64), csrrw(0, 0x305, 5), addi(1, 0, 9), 0, sw(1, 600, 0), addi(2, 0, 1)] + [0] * 10 + \
        [addi(20, 20, 1), csrrw(6, 0x341, 0), addi(6, 6, 8), csrrw(0, 0x341, 6), mret]

build("single"); build("single-trap")
for p in ("p0", "p1", "p2", "p3", "p4", "p5"): build(p)

R = {}
def rec(key, r): R[key] = r; return r[0]

ok = all([
    # 理想流水线：程序里手工插了 nop，没有任何硬件保护
    rec("p0", check("p0", SUM_NOP, delay=2, name="SUM（手工插入 nop）")),
    # 去掉 nop 后同一台机器得到错误的结果
    wrong("p0", RAW, 4, "连续相关", "x1=5 x2=1"),
    wrong("p0", SUM_B, 81, "求和循环（只补分支后的 nop）", "x1=-45 x2=-10"),
    # 停顿
    rec("p1", check("p1", SUM_B, delay=2, name="SUM（只补分支后的 nop）", stall=True)),
    check("p1", RAW, name="连续相关", stall=True),
    check("p1", LU, name="load-use", stall=True),
    # 前递
    rec("p2", check("p2", SUM_B, delay=2, name="SUM（只补分支后的 nop）")),
    check("p2", RAW, name="连续相关"),
    wrong("p2", LU, 5, "load-use", "M[512]=7 M[516]=1024 x1=7 x2=7 x3=1024"),
    # load-use 停顿
    check("p3", RAW, name="连续相关", loaduse=True),
    check("p3", LU, name="load-use", loaduse=True),
    rec("p3", check("p3", SUM_B, delay=2, name="SUM（只补分支后的 nop）", loaduse=True)),
    # 控制冒险
    rec("p4", check("p4", SUM, name="SUM", loaduse=True, flush=True)),
    check("p4", CALL, steps=6, name="jal", loaduse=True, flush=True),
    check("p4", LU, name="load-use", loaduse=True, flush=True),
    # 精确异常
    rec("p5", check("p5", SUM, name="SUM", loaduse=True, flush=True, exc=True)),
    check("p5", CALL, steps=6, name="jal", loaduse=True, flush=True, exc=True),
    check("p5", LU, name="load-use", loaduse=True, flush=True, exc=True),
    check("p5", RAW, name="连续相关", loaduse=True, flush=True, exc=True),
    check("p5", TRAP2, steps=10, single="single-trap", name="异常指令后面的 sw 不生效", loaduse=True, flush=True, exc=True),
    check("p5", TRAP, steps=TRAP_STEPS, single="single-trap", name="ecall、非法指令与 mret", loaduse=True, flush=True, exc=True),
])
# 流水线深度的简化模型：每条指令的时间先降后升，最小值出现在 20 级附近
import depth
times = {n: depth.time_per_instruction(n)[2] for n in (1, 5, 10, 20, 40)}
good = min(times, key=times.get) == 20 and times[5] < times[1] and times[40] > times[20]
print("PASS" if good else "FAIL", "depth.py", {n: round(t) for n, t in times.items()})
ok &= good

# 供正文引用的周期数
print()
print(f"{'阶段':6}{'指令条数':>8}{'周期数':>8}{'CPI':>8}")
for k, (_, C, n) in R.items(): print(f"{k:6}{n:8}{C:8}{C / n:8.3f}")

# 正文和幻灯片里的每一段代码，必须逐字出现在某个代码文件中（单行示意除外）
import re, glob
def strip(s):                      # 幻灯片上的代码可以去掉行尾注释
    return re.sub(r"(\S)[ \t]+(//|#).*$", r"\1", s, flags=re.M)
srcs = {"c": [open(f).read() for f in glob.glob("*.c") + glob.glob("*.h")],
        "python": [open(f).read() for f in glob.glob("*.py")]}
for k in srcs: srcs[k] += [strip(s) for s in srcs[k]]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md): continue
    for lang, blk in re.findall(r"```(c|python)\n(.*?)\n```", open(md).read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs[lang]):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
