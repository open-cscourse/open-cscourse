"""用 Verilator、Yosys 和 Icarus Verilog 测试本小节的 Verilog 代码：python3 test.py"""
import glob, os, random, re, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
os.chdir(HERE)
P321 = os.path.join(HERE, "../../../2-处理器微结构/1-计算机组成与单周期处理器/code")
P313 = os.path.join(HERE, "../../3-时序逻辑与状态机/code")
sys.path.insert(0, P321)
from asm import *                      # 3.2.1 的极简编码器

os.makedirs("build", exist_ok=True)
ok = True
shown = []          # 正文里可能引用的工具输出，最后检查 ```text 块


def test(name, cond, detail=""):
    global ok
    ok &= bool(cond)
    print("PASS" if cond else "FAIL", name, "" if cond else detail)
    shown.append(("PASS " if cond else "FAIL ") + name)    # 正文可以引用 test.py 自己的输出
    return bool(cond)


def sh(cmd, **kw):
    return subprocess.run(cmd, capture_output=True, text=True, **kw)


def lint(top, files):
    """用 -Wall 检查，返回 (是否成功, 输出中除报告行以外的各行)。"""
    r = sh(["verilator", "--lint-only", "-Wall", "--top-module", top, *files])
    lines = [l.rstrip() for l in (r.stdout + r.stderr).split("\n") if l.strip() and not l.startswith("- ")]
    return r.returncode == 0, lines


def build(top, files):
    """用 Verilator 把测试平台编译成可执行文件，要求 -Wall 下没有任何警告。"""
    d = f"build/obj_{top}"
    r = sh(["verilator", "--binary", "--timing", "-Wall", "-j", "4", "--Mdir", d, "--top-module", top, *files])
    warn = [l for l in (r.stdout + r.stderr).split("\n") if l.startswith("%")]
    test(f"Verilator -Wall 编译 {top} 没有警告", r.returncode == 0 and not warn, "\n".join(warn) + r.stderr[-500:])
    return f"{d}/V{top}"


def run(cmd, **kw):
    r = sh(cmd, **kw)
    assert r.returncode == 0, r.stderr
    return [l for l in r.stdout.split("\n") if l and not l.startswith("- ") and not l.startswith("$finish")]


M = lambda x: x & 0xffffffff

# ---------- 1. 每个可综合的模块单独用 -Wall 检查 ----------
RTL = ["mux2_gates", "mux2", "alu", "regfile", "control", "cpu", "swap_nb", "latch_good"]
for m in RTL:
    good, lines = lint(m, [f"{m}.v"] + (["alu.v", "regfile.v", "control.v"] if m == "cpu" else []))
    test(f"-Wall 检查 {m}.v 没有警告", good and not lines, "\n".join(lines))

# ---------- 2. 二选一选择器：两种写法穷举 ----------
exe = build("tb_mux2", ["tb_mux2.v", "mux2_gates.v", "mux2.v"])
test("mux2：门级写法与 assign 写法穷举一致", run([exe]) == ["mux2 errors=0"])

# ---------- 3. ALU：与 Python 的整数运算比较 ----------
def alu_ref(a, b, op):
    sa = a - (1 << 32) if a >> 31 else a
    sb = b - (1 << 32) if b >> 31 else b
    n = b & 31
    r = [a + b, a - b, a & b, a | b, a ^ b, a << n, a >> n, sa >> n, int(sa < sb), int(a < b)]
    return M(r[op]) if op < 10 else 0

rnd = random.Random(1)
edge = [0, 1, 2, 31, 32, 0x7fffffff, 0x80000000, 0xffffffff, 0xfffffff0, 0x12345678]
vecs = [(a, b, op) for a in edge for b in edge for op in range(16)]
vecs += [(rnd.getrandbits(32), rnd.getrandbits(32), rnd.randrange(16)) for _ in range(3000)]
with open("alu.vec", "w") as f:
    for a, b, op in vecs:
        f.write(f"{a:08x} {b:08x} {op:x} {alu_ref(a, b, op):08x}\n")
exe = build("tb_alu", ["tb_alu.v", "alu.v"])
test("alu：与 Python 的整数运算一致", run([exe]) == [f"alu vectors={len(vecs)} errors=0"])
os.remove("alu.vec")

# ---------- 4. 寄存器堆：与 3.1.3 里 s2.c 的寄存器堆行为比较 ----------
r = sh(["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-o", "build/regfile_ref", f"{P313}/regfile_ref.c"])
assert r.returncode == 0, r.stderr
rnd = random.Random(2)
lines = [f"1 2 {i} 1 {rnd.getrandbits(32):x}" for i in range(1, 32)]
lines += ["0 0 0 1 deadbeef"]                        # 写 x0 没有效果
lines += [f"{rnd.randrange(32)} {rnd.randrange(32)} {rnd.randrange(32)} {rnd.randrange(2)} {rnd.getrandbits(32):x}" for _ in range(500)]
open("regfile.in", "w").write("\n".join(lines) + "\n")
exe = build("tb_regfile", ["tb_regfile.v", "regfile.v"])
want = run(["build/regfile_ref"], input=open("regfile.in").read())
got = run([exe])
norm = lambda ls: [[int(v, 16) for v in l.split()] for l in ls]
want, got = norm(want), norm(got)
test("regfile：500 多个周期的两个读口与 C 的寄存器堆逐周期一致", got == want and len(got) == len(lines), f"{len(got)} {len(want)}")
os.remove("regfile.in")

# ---------- 5. 阻塞与非阻塞赋值：与 swap.c 比较 ----------
r = sh(["verilator", "--binary", "--timing", "-Wall", "-Wno-BLKSEQ", "-j", "4", "--Mdir", "build/obj_tb_swap",
        "--top-module", "tb_swap", "tb_swap.v", "swap_nb.v", "swap_blk.v"])
warn = [l for l in (r.stdout + r.stderr).split("\n") if l.startswith("%")]
test("tb_swap：除了预期的 BLKSEQ 以外没有警告", r.returncode == 0 and not warn, "\n".join(warn) + r.stderr[-500:])
r = sh(["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-o", "build/swap", "swap.c"])
assert r.returncode == 0, r.stderr
v_out, c_out = run(["build/obj_tb_swap/Vtb_swap"]), run(["build/swap"])
v_all = v_out
v_out = [l for l in v_all if l.startswith("nb")] + [l for l in v_all if l.startswith("blk")]   # C 先打印 nb 再打印 blk
shown += v_all
test("swap：Verilog 与 C 的输出一致", v_out == c_out, f"{v_out} {c_out}")
test("swap：非阻塞版本每周期互换，阻塞版本两个寄存器都变成 b",
     [l for l in v_out if l.startswith("nb")] == ["nb  3 5", "nb  5 3", "nb  3 5", "nb  5 3"] and
     [l for l in v_out if l.startswith("blk")] == ["blk 3 5", "blk 5 5", "blk 5 5", "blk 5 5"])
good, lines = lint("swap_blk", ["swap_blk.v"])
test("swap_blk：Verilator 报告 BLKSEQ", not good and any("%Warning-BLKSEQ" in l for l in lines))

# ---------- 6. 控制存储器与 3.2.1 的 s7.c 一一对应 ----------
def rows_c(path):
    s = open(path).read()
    s = s[s.index("rom[128]"):]
    return {int(m[0], 16): [t.strip() for t in m[1].split(",")]
            for m in re.findall(r"\[(0x[0-9a-f]+)\]\s*=\s*\{([^}]*)\}", s)}

def rows_v(path):
    s = open(path).read()
    return {int(m[0], 16): [re.sub(r"^1'b", "", t.strip()) for t in m[1].split(",")]
            for m in re.findall(r"7'h([0-9a-f]+):\s+word\s*=\s*\{([^}]*)\}", s)}

rc, rv = rows_c(f"{P321}/s7.c"), rows_v("control.v")
test("control.v 的 6 行控制字与 s7.c 的 rom 逐项相同", len(rc) == 6 and rc == rv, f"{rc}\n{rv}")

# 正文的控制存储器图（fig/control.typ）里的各位，与 control.v 的控制字相同
CONST = {"IMM_I": "00", "IMM_S": "01", "IMM_B": "10", "IMM_J": "11", "WB_ALU": "00", "WB_MEM": "01",
         "WB_PC4": "10", "ALU_ADD": "0", "ALU_FUNCT": "1", "0": "0", "1": "1"}
fig = {int(m[0], 16): [t.strip().strip('"') for t in m[1].split(",")][:9]
       for m in re.findall(r'\("7\'h([0-9a-f]+)",([^)]*)\)', open("../fig/control.typ").read())}
test("fig/control.typ 的各行与 control.v 相同", fig == {k: [CONST[t] for t in v] for k, v in rv.items()}, str(fig))

# ---------- 7. 处理器：与 3.2.1 的 C 模拟器逐周期比对 ----------
sim_srcs = ["tb_cpu.v", "cpu.v", "alu.v", "regfile.v", "control.v"]
exe = build("tb_cpu", sim_srcs)
r = sh(["iverilog", "-g2012", "-o", "build/cpu.vvp", *sim_srcs])
test("Icarus Verilog 也能编译处理器", r.returncode == 0, r.stderr)
r = sh(["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O1", f"-I{P321}", "-o", "build/trace", "trace.c", f"{P321}/s7.c"])
assert r.returncode == 0, r.stderr

def trace_c(prog, cycles):
    open("build/prog.hex", "w").write("".join(f"{M(w):08x}\n" for w in prog))
    return run(["build/trace", "build/prog.hex", str(cycles)])

def trace_v(prog, cycles):
    return run([exe, "+prog=build/prog.hex", f"+cycles={cycles}"])

def trace_i(prog, cycles):
    return [l for l in run(["vvp", "build/cpu.vvp", "+prog=build/prog.hex", f"+cycles={cycles}"])
            if re.match(r"^([0-9a-f]{8}|M )", l)]

def compare(name, prog, cycles, final=None, quiet=False):
    c = trace_c(prog, cycles)
    v = trace_v(prog, cycles)
    i = trace_i(prog, cycles)
    same = c == v and len(c) >= cycles
    test(f"{name}：Verilator 与 C 模拟器逐周期一致", same,
         next((f"第 {k} 个周期 C={a} V={b}" for k, (a, b) in enumerate(zip(c, v)) if a != b), f"{len(c)} {len(v)}"))
    test(f"{name}：Icarus Verilog 与 C 模拟器逐周期一致", c == i)
    if final:
        regs = c[cycles - 1].split()
        pc = int(regs[0], 16)
        xs = {f"x{k}": int(t, 16) for k, t in enumerate(regs[1:], 1)}
        mem = {l.split()[1]: int(l.split()[2], 16) for l in c[cycles:]}
        for want in final.split():
            k, val = want.split("=")
            got = pc if k == "pc" else xs[k] if k[0] == "x" else mem[k[2:-1]]
            test(f"{name}：{want}", M(got) == M(int(val)), f"实际 {got}")
        if not quiet:
            shown.append(f"{name}：{cycles} 个周期，PC 和 x1 到 x31 逐周期一致")
    return c

# 3.2.1 的 test.py 里的两个程序（周期数相同）
SUM = [addi(1, 0, 0), addi(2, 0, 10), add(1, 1, 2), addi(2, 2, -1), beq(2, 0, 8), beq(0, 0, -12),
       sw(1, 512, 0), lw(3, 512, 0)]
SUM_CYCLES = 2 + 10 * 4 - 1 + 2
CALL = [addi(5, 0, 3), jal(1, 12), addi(6, 0, 99), addi(6, 0, 98),
        add(7, 5, 5), sub(8, 0, 5), jal(0, -12)]
compare("求和循环", SUM, SUM_CYCLES, "pc=32 x1=55 x3=55 M[512]=55")
compare("函数调用", CALL, 6, "pc=16 x1=8 x5=3 x6=98 x7=6 x8=-3")

# 随机程序：七种指令混合，分支和跳转的目标都在程序之内，再加上表里没有的操作码
def random_program(rnd, n=32):
    prog = []
    for i in range(n - 1):
        k = rnd.randrange(22) if i >= 6 else 0                 # 开头先给寄存器赋一些值
        rd, a, b = (rnd.randrange(8) for _ in range(3))        # 只用 x0 到 x7，让寄存器之间频繁相互作用
        t = rnd.randrange(i + 1, n) if rnd.random() < 0.8 else rnd.randrange(n)   # 多数向前跳
        off = 4 * (t - i)
        if k < 5:    prog.append(addi(rd, a, rnd.randrange(-2048, 2048)))
        elif k < 8:  prog.append(add(rd, a, b))
        elif k < 10: prog.append(sub(rd, a, b))
        elif k < 13: prog.append(sw(a, rnd.randrange(-2048, 2048), b))
        elif k < 16: prog.append(lw(rd, rnd.randrange(-2048, 2048), a))
        elif k < 19: prog.append(beq(a, b, off))
        elif k < 20: prog.append(jal(rd, off))
        elif k < 21: prog.append(addi(rd, 0, rnd.randrange(-8, 8)))
        else:        prog.append(rnd.choice([0, 0x00000073, 0xffffffff, 0x0000007f]))
    prog.append(jal(0, -4 * (n - 1)))
    return prog

rnd = random.Random(2026)
bad = stores = busy = 0
for k in range(40):
    prog = random_program(rnd)
    c, v = trace_c(prog, 300), trace_v(prog, 300)
    bad += c != v
    stores += len(c) > 300
    busy += sum(t != "00000000" for t in c[299].split()) > 5
test("40 个随机程序各运行 300 个周期，每周期的 PC、x1 到 x31 都与 C 模拟器相同", bad == 0, f"{bad} 个程序不一致")
test("随机程序确实访问了存储器并改变了寄存器", stores > 20 and busy > 20, f"{stores} {busy}")

# ---------- 8. 锁存器 ----------
good, lines = lint("latch_bad", ["latch_bad.v"])
test("latch_bad：Verilator 报告 LATCH", not good and any("%Warning-LATCH" in l for l in lines))
shown += lines
good, lines = lint("latch_bad_case", ["latch_bad_case.v"])
test("latch_bad_case：Verilator 报告 CASEINCOMPLETE", not good and any("%Warning-CASEINCOMPLETE" in l for l in lines))
shown += lines

# ---------- 9. Yosys 综合 ----------
def yosys(script):
    r = sh(["yosys", "-p", script])
    assert r.returncode == 0, r.stdout[-800:]
    out = r.stdout
    return out[out.rindex("Printing statistics"):] if "Printing statistics" in out else out, out

def cells(stat):
    """从 stat 输出里取出各个模块的单元总数和各类单元的数目。"""
    return {t[0]: int(t[1]) for t in re.findall(r"^\s+(\$_\w+_)\s+(\d+)$", stat, re.M)}

def keep(stat):
    """正文引用的是 stat 输出里的这几类行。"""
    return [l.rstrip() for l in stat.split("\n")
            if re.match(r"^(=== .* ===|\s+Number of cells:\s+\d+|\s+\$_\w+_\s+\d+)$", l)]

st, out = yosys("read_verilog latch_bad.v; synth -top latch_bad; stat")
test("latch_bad：Yosys 综合出 8 个锁存器", cells(st).get("$_DLATCH_N_") == 8 or cells(st).get("$_DLATCH_P_") == 8, str(cells(st)))
shown += keep(st)
st, out = yosys("read_verilog latch_bad_case.v; synth -top latch_bad_case; stat")
test("latch_bad_case：Yosys 也综合出 8 个锁存器", cells(st).get("$_DLATCH_N_") == 8 or cells(st).get("$_DLATCH_P_") == 8, str(cells(st)))
st, out = yosys("read_verilog latch_good.v; synth -top latch_good; stat")
test("latch_good：Yosys 没有综合出锁存器", not any("LATCH" in k for k in cells(st)))

st, out = yosys("read_verilog mux2_gates.v mux2.v; synth -top mux2; abc -g NAND; opt_clean; stat")
test("mux2：映射到与非门之后是 3 个与非门和 1 个非门", cells(st) == {"$_NAND_": 3, "$_NOT_": 1}, str(cells(st)))
shown += keep(st)

RTLF = "read_verilog cpu.v control.v alu.v regfile.v; "
st, out = yosys(RTLF + "synth -top cpu; stat")
shown += keep(st)
mods = re.findall(r"=== (\w+) ===\n(?:.*\n)*?\s+Number of cells:\s+(\d+)", st)
test("层次化综合报告了 cpu、alu、control、regfile 四个模块", {m for m, _ in mods} >= {"cpu", "alu", "control", "regfile"}, str(mods))
st, out = yosys(RTLF + "hierarchy -top cpu; flatten -noscopeinfo; synth -top cpu; stat")
flat = cells(st)
shown += keep(st)
ffs = sum(v for k, v in flat.items() if "DFF" in k)
test("展平后的 cpu 有 1024 个触发器（31 × 32 个寄存器和 32 位 PC），没有锁存器", ffs == 1024 and not any("LATCH" in k for k in flat), str(flat))
st, out = yosys(RTLF + "hierarchy -top cpu; flatten -noscopeinfo; synth -top cpu; abc -g NAND; opt_clean; stat")
nand = cells(st)
shown += keep(st)
test("只用与非门、非门和触发器", set(nand) <= {"$_NAND_", "$_NOT_"} | {k for k in nand if "DFF" in k}, str(nand))
st, out = yosys("read_verilog alu.v; synth -top alu; abc -g NAND; opt_clean; stat")
shown += keep(st)

# 正文说两个带使能的触发器是 PC 的最低两位：从综合后的网表里确认
r = sh(["yosys", "-q", "-p", RTLF + "hierarchy -top cpu; flatten -noscopeinfo; synth -top cpu; abc -g NAND; opt_clean; "
        "write_verilog -noattr build/cpu_syn.v"])
assert r.returncode == 0, r.stdout[-800:]
en = re.findall(r"else if \(\w+\) pc_reg\[(\d+)\] <=", open("build/cpu_syn.v").read())
test("综合后 PC 只有第 0、1 位的触发器带使能", sorted(en) == ["0", "1"], str(en))

# 综合后的交换电路仍然是两种不同的电路：把 Yosys 输出的网表再仿真一遍，结果与综合前相同
r = sh(["yosys", "-q", "-p", "read_verilog swap_nb.v swap_blk.v; synth; write_verilog -noattr build/swap_syn.v"])
assert r.returncode == 0, r.stdout[-800:]
r = sh(["iverilog", "-g2012", "-o", "build/swap_syn.vvp", "tb_swap.v", "build/swap_syn.v"])
assert r.returncode == 0, r.stderr
test("swap：综合后的网表仿真结果与综合前相同", run(["vvp", "build/swap_syn.vvp"])[:8] == v_all, "")

# ---------- 10. 正文和幻灯片里的代码 ----------
def strip_comments(s, mark):
    return re.sub(r"(\S)[ \t]+" + re.escape(mark) + r".*$", r"\1", s, flags=re.M)

def sources(patterns, mark, extra=()):
    srcs = [open(f).read() for p in patterns for f in glob.glob(p)] + [open(f).read() for f in extra]
    return srcs + [strip_comments(s, mark) for s in srcs]

checks = {
    "verilog": sources(["*.v"], "//"),
    "c": sources(["*.c", "*.h"], "//", [f"{P321}/s7.c"]),
    "scala": sources(["*.scala"], "//"),
}
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md): continue
    text = open(md).read()
    for lang, srcs in checks.items():
        for blk in re.findall(r"```" + lang + r"\n(.*?)\n```", text, re.S):
            if "\n" in blk and not any(blk in s for s in srcs):
                ok = False
                print("FAIL", md, f"里的 {lang} 代码与 code/ 不一致：", blk.split("\n")[0])
    for blk in re.findall(r"```text\n(.*?)\n```", text, re.S):
        for line in blk.split("\n"):
            if line.rstrip() not in shown:
                ok = False
                print("FAIL", md, "里的运行结果不是工具的真实输出：", line)
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
