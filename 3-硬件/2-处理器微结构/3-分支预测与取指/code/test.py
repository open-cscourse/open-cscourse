"""编译并测试本小节的各个模拟器：python3 test.py

每个阶段都要满足：最终的寄存器和内存与单周期处理器逐字相同；完成的指令条数正确；
周期数与一个独立的计时模型给出的结果恰好相等（多一个周期结果不变，少一个周期还差一条指令）；
前端预测错误的次数也与独立模型一致。最后检查各预测器的准确率排序和 CPI 是否符合预期。
"""
import subprocess, os, sys, glob, re
from asm import *
from progs import *
os.chdir(os.path.dirname(os.path.abspath(__file__)))

def build(name, *srcs):
    subprocess.run(["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O1", "-o", f"./{name}",
                    *(srcs or (f"{name}.c", "main.c", "bp.c"))], check=True)

def run(exe, cycles, prog, mem=None, bp=None):
    args = [f"./{exe}", str(cycles), *([f"bp={bp}"] if bp else []),
            *[f"M{a}={v}" for a, v in (mem or {}).items()], *[f"{i & 0xffffffff:08x}" for i in prog]]
    return subprocess.run(args, capture_output=True, text=True, check=True).stdout.split()

def state(out):                     # 去掉 PC 和统计量，只留下寄存器与内存
    return sorted(w for w in out if not w.startswith(("pc=", "retired=", "control=", "miss=")))

def stat(out, key):
    return int(next(w for w in out if w.startswith(key + "=")).split("=")[1])

# ---------------------------------------------------------------------------
# 一个只有指令语义的参考解释器，给出程序实际执行的指令序列，供计时模型使用。
def trace(prog, steps=None, mem=None):
    regs, mem, csr = [0] * 32, dict(mem or {}), {0x305: 0, 0x341: 0, 0x342: 0}
    pc, out = 0, []
    def trap(cause):
        nonlocal pc
        csr[0x341], csr[0x342], pc = pc, cause, csr[0x305]
    while (len(out) < steps) if steps else pc // 4 < len(prog):
        w = prog[pc // 4] if pc // 4 < len(prog) else 0
        op, rd, rs1, rs2 = w & 0x7f, w >> 7 & 31, w >> 15 & 31, w >> 20 & 31
        f3, imm_i = w >> 12 & 7, ((w >> 20) ^ 0x800) - 0x800
        sg = lambda v: v - (1 << 32) if v >> 31 else v
        nxt, taken, e = pc + 4, False, dict(rd=rd, src=[], pc=pc)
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
            a, b = regs[rs1], regs[rs2]
            taken = {0: a == b, 1: a != b, 4: sg(a) < sg(b), 5: sg(a) >= sg(b)}.get(f3, False)
            e.update(kind="branch", src=[rs1, rs2], rd=0, target=pc + imm)
            if taken: nxt = pc + imm
        elif op == 0x6f:
            imm = ((w >> 31 << 20 | (w >> 12 & 255) << 12 | (w >> 20 & 1) << 11 | (w >> 21 & 1023) << 1) ^ 0x100000) - 0x100000
            e.update(kind="jal", target=pc + imm); taken, nxt = True, pc + imm
            if rd: regs[rd] = pc + 4
        elif op == 0x67:
            nxt = (regs[rs1] + imm_i) & ~1 & 0xffffffff
            e.update(kind="jalr", src=[rs1], target=nxt); taken = True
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
        e.update(taken=taken, next=nxt, call=e["kind"] in ("jal", "jalr") and rd == 1,
                 ret=e["kind"] == "jalr" and rd == 0 and rs1 == 1)
        out.append(e)
        pc = nxt
    return out

# ---------------------------------------------------------------------------
# 预测器的独立实现，与 bp.c 同样的规则。
class Static:
    def __init__(self, backward): self.backward = backward
    def predict(self, pc, tgt): return self.backward and tgt < pc
    def update(self, pc, taken): pass

class OneBit:
    def __init__(self): self.t = [0] * 256
    def predict(self, pc, tgt): return bool(self.t[pc // 4 % 256])
    def update(self, pc, taken): self.t[pc // 4 % 256] = int(taken)

class TwoBit:
    def __init__(self): self.t = [0] * 256
    def predict(self, pc, tgt): return self.t[pc // 4 % 256] >= 2
    def update(self, pc, taken):
        i = pc // 4 % 256; self.t[i] = min(3, self.t[i] + 1) if taken else max(0, self.t[i] - 1)

class Gshare:
    def __init__(self, bits=5): self.t, self.h, self.mask = [0] * 256, 0, (1 << bits) - 1
    def idx(self, pc): return (pc // 4 ^ self.h) % 256
    def predict(self, pc, tgt): return self.t[self.idx(pc)] >= 2
    def update(self, pc, taken):
        i = self.idx(pc); self.t[i] = min(3, self.t[i] + 1) if taken else max(0, self.t[i] - 1)
        self.h = (self.h << 1 | int(taken)) & self.mask

class Tournament:
    def __init__(self): self.a, self.b, self.c = TwoBit(), Gshare(), [0] * 256
    def predict(self, pc, tgt):
        return (self.b if self.c[pc // 4 % 256] >= 2 else self.a).predict(pc, tgt)
    def update(self, pc, taken):
        pa, pb, i = self.a.predict(pc, 0), self.b.predict(pc, 0), pc // 4 % 256
        if pa != pb: self.c[i] = min(3, self.c[i] + 1) if pb == taken else max(0, self.c[i] - 1)
        self.a.update(pc, taken); self.b.update(pc, taken)

PREDICTORS = {"never": lambda: Static(False), "btfn": lambda: Static(True), "one_bit": OneBit,
              "two_bit": TwoBit, "gshare": Gshare, "tournament": Tournament}

def accuracy(tr, name, only=None):
    """只看条件分支的记录，返回（分支条数，预测错误的条数）。only 给出时只统计那一个地址上的分支，
    但预测器仍然看到全部分支。"""
    p, n, miss = PREDICTORS[name](), 0, 0
    for t in tr:
        if t["kind"] == "branch":
            if only in (None, t["pc"]):
                n += 1; miss += p.predict(t["pc"], t["target"]) != t["taken"]
            p.update(t["pc"], t["taken"])
    return n, miss

def frontend(tr, decode=True, pred="never", btb=0, ras=0):
    """对每条控制转移指令给出前端造成的损失周期数（0、1 或 2），以及预测错误的条数。"""
    p, table, stack, top = PREDICTORS[pred](), {}, [0] * max(ras, 1), 0
    pen, miss = [], 0
    for t in tr:
        d = 0
        if t["kind"] in ("branch", "jal", "jalr"):
            pc, tgt = t["pc"], t["target"]
            hit = btb and table.get(pc // 4 % btb, (None,))[0] == pc
            guess = table[pc // 4 % btb][1] if hit else pc + 4
            pnext = guess
            if decode:
                if t["kind"] == "branch": pnext = tgt if p.predict(pc, tgt) else pc + 4
                if t["kind"] == "jal": pnext = tgt
                if ras and t["ret"]: top -= 1; pnext = stack[top % ras]
                if ras and t["call"]: stack[top % ras] = pc + 4; top += 1
            d = 2 if pnext != t["next"] else 1 if pnext != guess else 0
            miss += d == 2
            if t["kind"] == "branch": p.update(pc, t["taken"])
            if t["taken"] and btb: table[pc // 4 % btb] = (pc, t["next"])
        pen.append(d)
    return pen, miss

# 独立的计时模型：给出第 i 条指令进入 EX 级的周期 e[i]，最后一条指令在 e 之后第 2 个周期写回。
# 周期从 1 开始数，第一条指令在第 1 个周期取指，因此 e[0] = 3。pen[i] 是第 i 条指令造成的前端损失。
def cycles(tr, pen):
    e, last = [], {}
    for i, t in enumerate(tr):
        lo = e[-1] + 1 + pen[i - 1] if e else 3                         # 前端损失：后面的指令晚到
        for r in t["src"]:
            if r and r in last and tr[last[r]]["kind"] == "load":
                lo = max(lo, e[last[r]] + 2)                             # load-use 停顿一个周期
        if i and tr[i - 1]["kind"] in ("trap", "mret"): lo = max(lo, e[-1] + 5)
        if i and t["kind"] == "csrrw": lo = max(lo, e[-1] + 4)           # 等流水线排空
        e.append(lo)
        if t["rd"] and t["kind"] not in ("store", "branch"): last[t["rd"]] = i
    return e[-1] + 2

def check(stage, prog, steps=None, mem=None, name="", bp=None, **cfg):
    """在 stage 上运行 prog，与单周期处理器的结果比较，并检查周期数和预测错误的条数。
    cfg 描述前端：decode（译码级预测）、pred、btb、ras。"""
    tr = trace(prog, steps, mem)
    n = sum(t["kind"] != "trap" for t in tr)
    pen, miss = frontend(tr, pred=bp or "never", **cfg)
    C = cycles(tr, pen)
    ref = state(run("single", len(tr), prog, mem))
    got, short, long_ = run(stage, C, prog, mem, bp), run(stage, C - 1, prog, mem, bp), run(stage, C + 5, prog, mem, bp)
    nctl = sum(t["kind"] in ("branch", "jal", "jalr") for t in tr)
    ok = (state(got) == ref and stat(got, "retired") == n and stat(short, "retired") == n - 1
          and state(long_) == ref and stat(got, "control") == nctl and stat(got, "miss") == miss)
    print("PASS" if ok else "FAIL", stage, name, bp or "", f"{C} 个周期完成 {n} 条指令，{nctl} 次控制转移，错 {miss} 次",
          "" if ok else f"\n  得到 {got}\n  期望 {ref} retired={n} control={nctl} miss={miss}")
    return ok, C, n, miss

# ---------------------------------------------------------------------------
NOP = addi(0, 0, 0)
SUM = [addi(1, 0, 0), addi(2, 0, 10),
       add(1, 1, 2), addi(2, 2, -1), beq(2, 0, 8), beq(0, 0, -12),
       sw(1, 512, 0), lw(3, 512, 0)]
LU = [addi(1, 0, 7), sw(1, 512, 0), lw(2, 512, 0), add(3, 2, 2), sw(3, 516, 0)]
CALL = [addi(5, 0, 3), jal(1, 12), addi(6, 0, 99), addi(6, 0, 98),
        add(7, 5, 5), sub(8, 0, 5), jal(0, -12)]
TRAP = [addi(5, 0, 64), csrrw(0, 0x305, 5), ecall, addi(10, 0, 1), 0, addi(11, 0, 2)] + [0] * 10 + \
       [addi(20, 20, 1), csrrw(6, 0x341, 0), addi(6, 6, 4), csrrw(0, 0x341, 6), mret]
TRAP2 = [addi(5, 0, 64), csrrw(0, 0x305, 5), addi(1, 0, 9), 0, sw(1, 600, 0), addi(2, 0, 1)] + [0] * 10 + \
        [addi(20, 20, 1), csrrw(6, 0x341, 0), addi(6, 6, 8), csrrw(0, 0x341, 6), mret]
# 新增的指令：bne、blt、bge 与 jalr。比较的是有符号数，jalr 把返回地址写进 rd。
NEWOPS = assemble("""
        addi t0, zero, -5
        addi t1, zero, 3
        blt  t0, t1, a          # -5 < 3，成立
        addi s0, zero, 99       # 被跳过
a:      bge  t0, t1, b          # -5 >= 3，不成立
        addi s1, zero, 1
b:      bne  t0, t1, c          # 成立
        addi s2, zero, 99       # 被跳过
c:      addi t2, zero, 44
        jalr ra, t2, 0          # 跳到地址 44，ra 得到返回地址 40
        addi s3, zero, 99       # 被跳过
        sw   ra, 512(zero)
""")

for b in ("single", "b0", "b1", "b2", "b3"): build(b)
build("bpsim", "bpsim.c", "bp.c")

R = {}
def rec(key, r): R[key] = r; return r[0]
STAGES = {"b0": dict(decode=False), "b1": dict(), "b2": dict(btb=16), "b3": dict(btb=16, ras=8)}

ok = True
# 回归：上一小节的程序和异常测试，在每一个阶段上都必须通过
for st, cfg in STAGES.items():
    ok &= all([check(st, SUM, name="SUM", **cfg)[0], check(st, CALL, steps=6, name="jal", **cfg)[0],
               check(st, LU, name="load-use", **cfg)[0], check(st, NEWOPS, name="bne、blt、bge、jalr", **cfg)[0],
               check(st, TRAP2, steps=10, name="异常指令后面的 sw 不生效", **cfg)[0],
               check(st, TRAP, steps=16, name="ecall、非法指令与 mret", **cfg)[0]])

# ---------------------------------------------------------------------------
# 预测器的比较。先只看分支记录：C 实现（bpsim）与 Python 里独立写的实现必须给出完全相同的错误条数。
ORDER = ["never", "btfn", "one_bit", "two_bit", "gshare", "tournament"]
TR = {k: trace(p, None, m) for k, (p, m) in PROGS.items()}
acc = {}
for k, tr in TR.items():
    recs = "".join(f"{t['pc']} {t['target']} {int(t['taken'])}\n" for t in tr if t["kind"] == "branch")
    for name in ORDER:
        out = subprocess.run(["./bpsim", name], input=recs, capture_output=True, text=True).stdout.strip()
        n, miss = accuracy(tr, name)
        good = out == f"branches={n} miss={miss}"
        ok &= good
        if not good: print("FAIL bpsim", k, name, out, n, miss)
        acc[k, name] = 1 - miss / n
print("PASS" if ok else "FAIL", "bpsim 与 Python 实现的预测错误条数一致")
print()
print(f"{'准确率 %':10}" + "".join(f"{k:>8}" for k in TR))
for name in ORDER: print(f"{name:10}" + "".join(f"{100 * acc[k, name]:8.1f}" for k in TR))

# 同样的程序放进流水线：结果与单周期处理器相同，周期数和预测错误的条数与独立模型相同
cpi = {}
for k, (prog, mem) in PROGS.items():
    r = check("b0", prog, mem=mem, name=k, decode=False); ok &= r[0]; cpi["b0", k, "-"] = r[1] / r[2]
    for name in ORDER:
        r = check("b1", prog, mem=mem, bp=name, name=k); ok &= r[0]; cpi["b1", k, name] = r[1] / r[2]
    r = check("b2", prog, mem=mem, bp="gshare", name=k, btb=16); ok &= r[0]; cpi["b2", k, "gshare"] = r[1] / r[2]
    r = check("b3", prog, mem=mem, bp="gshare", name=k, btb=16, ras=8); ok &= r[0]; cpi["b3", k, "gshare"] = r[1] / r[2]
print()
print(f"{'CPI':18}" + "".join(f"{k:>8}" for k in TR))
print(f"{'b0 不预测':18}" + "".join(f"{cpi['b0', k, '-']:8.3f}" for k in TR))
for name in ORDER: print(f"{'b1 ' + name:18}" + "".join(f"{cpi['b1', k, name]:8.3f}" for k in TR))
print(f"{'b2 gshare+BTB':18}" + "".join(f"{cpi['b2', k, 'gshare']:8.3f}" for k in TR))
print(f"{'b3 +RAS':18}" + "".join(f"{cpi['b3', k, 'gshare']:8.3f}" for k in TR))

# 误预测代价与 CPI 的关系：不预测时（b0）每次跳转都损失两个周期，总周期数可以拆成四项
def cpi_model(n, stalls, miss, penalty=2):
    """n 条指令的程序：每条指令一个周期，加上流水线填充的 4 个周期、load-use 的停顿，
    以及每次预测错误损失的 penalty 个周期。"""
    return (n + 4 + stalls + penalty * miss) / n

for k, tr in TR.items():
    n = len(tr)
    stalls = cycles(tr, [0] * n) - (n + 4)
    pen, miss = frontend(tr, decode=False)
    good = abs(cpi_model(n, stalls, miss) - cpi["b0", k, "-"]) < 1e-9
    ok &= good
    print("PASS" if good else "FAIL", "CPI 公式", k, f"n={n} 停顿={stalls} 跳转={miss} CPI={cpi_model(n, stalls, miss):.3f}")

# 准确率排序与 CPI 的预期
def claim(cond, text):
    global ok
    ok &= bool(cond)
    print("PASS" if cond else "FAIL", text)
claim(all(acc[k, "btfn"] > acc[k, "never"] for k in TR), "向后跳转预测跳转比总不跳转更准")
claim(all(acc[k, "two_bit"] >= acc[k, "one_bit"] for k in TR) and acc["NEST", "two_bit"] > acc["NEST", "one_bit"] + 0.1,
      "2 位计数器不比 1 位差，在嵌套循环上明显更好")
claim(all(acc[k, "gshare"] > acc[k, "two_bit"] + 0.05 for k in ("NEST", "CORR", "CALLS")),
      "全局历史在嵌套循环、相关分支和调用程序上比 2 位计数器高出 5 个百分点以上")
b2 = [accuracy(TR["CORR"], n, 32) for n in ("two_bit", "gshare")]
claim(1 - b2[0][1] / b2[0][0] < 0.55 and 1 - b2[1][1] / b2[1][0] > 0.95,
      "与前一个分支相关的那条分支：2 位计数器约一半预测错，gshare 几乎全对")
claim(all(acc[k, "tournament"] >= acc[k, "two_bit"] and acc[k, "tournament"] >= acc[k, "gshare"] - 0.02 for k in TR),
      "锦标赛预测器不比 2 位计数器差，与 gshare 相差不超过 2 个百分点")
claim(all(cpi["b1", k, "gshare"] < cpi["b0", k, "-"] for k in TR), "译码级用 gshare 预测让 CPI 低于不预测")
claim(all(cpi["b2", k, "gshare"] < cpi["b1", k, "gshare"] for k in TR), "加上 BTB 之后 CPI 继续下降")
claim(cpi["b3", "CALLS", "gshare"] < cpi["b2", "CALLS", "gshare"] - 0.03 and
      all(cpi["b3", k, "gshare"] == cpi["b2", k, "gshare"] for k in ("NEST", "CORR", "SORT")),
      "返回地址栈只对有函数调用的程序有帮助")

# 正文里引用的具体数字
from collections import Counter
cited = {("NEST", "never"): 20.7, ("CORR", "never"): 46.6, ("SORT", "never"): 15.1, ("CALLS", "never"): 72.1,
         ("NEST", "btfn"): 79.3, ("CORR", "btfn"): 71.4, ("SORT", "btfn"): 59.8, ("CALLS", "btfn"): 85.0,
         ("NEST", "one_bit"): 58.7, ("SORT", "one_bit"): 79.1, ("NEST", "two_bit"): 76.7, ("SORT", "two_bit"): 84.9,
         ("NEST", "gshare"): 91.3, ("CALLS", "gshare"): 96.4, ("SORT", "gshare"): 81.9,
         ("NEST", "tournament"): 94.0, ("CORR", "tournament"): 83.4, ("SORT", "tournament"): 85.4, ("CALLS", "tournament"): 95.0}
claim(all(round(100 * acc[k], 1) == v for k, v in cited.items()), "正文引用的各项准确率")
claim([accuracy(TR["NEST"], n)[1] for n in ORDER] == [119, 31, 62, 35, 13, 9], "嵌套循环上各预测器的预测错误条数")
claim([round(100 * (1 - m / n), 1) for n, m in (accuracy(TR["CORR"], p, 32) for p in ("two_bit", "gshare"))] == [49.0, 98.0],
      "分支二单独的准确率")
def kinds(prog, **cfg):
    tr = trace(prog, None, PROGS_BY_ID[id(prog)]); pen, _ = frontend(tr, pred="gshare", **cfg)
    return tr, pen
PROGS_BY_ID = {id(p): m for p, m in PROGS.values()}
tr, pen = kinds(NEST, btb=16)
claim(Counter((t["pc"], t["taken"], d) for t, d in zip(tr, pen) if d) == Counter({(28, False, 1): 30, (28, True, 2): 9, (36, True, 2): 3, (36, False, 2): 1}),
      "嵌套循环加 BTB 之后，损失一个周期的 30 次全是内层回跳分支的退出")
tr, pen = kinds(CALLS, btb=16)
claim(Counter((t["kind"], d) for t, d in zip(tr, pen) if d)[("jalr", 2)] == 80, "只有 BTB 时，160 次返回里有 80 次预测错误")
tr, pen = kinds(CALLS, btb=16, ras=8)
claim(Counter((t["kind"], d) for t, d in zip(tr, pen) if d)[("jalr", 2)] == 0 and
      Counter((t["kind"], d) for t, d in zip(tr, pen) if d)[("jalr", 1)] == 80, "加了 RAS 之后返回都预测正确，其中 80 次要等译码级纠正")

# 返回地址栈只有 8 项：递归深度超过 8 时，最早压入的返回地址被覆盖，每次调用至少多错一次
deep = check("b3", CALLS_DEEP, name="递归深度 12", bp="gshare", btb=16, ras=8)
shallow = check("b3", CALLS, name="递归深度 5", bp="gshare", btb=16, ras=8)
claim(deep[0] and shallow[0] and deep[3] > shallow[3] + 20, "递归深度超过返回地址栈的容量之后，预测错误明显增加")

# 谓词执行与分支的取舍
def break_even(extra, penalty):
    """谓词的写法每次多执行 extra 条指令，预测错误一次损失 penalty 个周期。
    预测错误的比例超过这个值时，谓词的写法更快（比例大于 1 说明永远不划算）。"""
    return extra / penalty

claim(break_even(2, 2) >= 1 and abs(break_even(2, 15) - 2 / 15) < 1e-12,
      "五级流水线上谓词写法划不来，十五级流水线上预测错误率超过 13% 就划得来")

# 条件选择的示例程序
build("predicate", "predicate.c")
good = subprocess.run(["./predicate"], capture_output=True, text=True).stdout.strip() == "OK"
claim(good, "条件选择与带分支的写法结果相同")

# 正文和幻灯片里的每一段代码，必须逐字出现在某个代码文件中（单行示意除外）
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
