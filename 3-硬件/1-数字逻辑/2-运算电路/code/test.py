"""测试本小节的全部代码：python3 test.py"""
import os, re, glob, sys, random
from itertools import product
os.chdir(os.path.dirname(os.path.abspath(__file__)))
from gates import Circuit, check
from timing import depth, critical_path
from bits import to_bits, from_bits, signed
from adder import half_adder, full_adder, ripple_adder, adder_circuit, add
from addsub import addsub, flags
from lookahead import carry_unit, lookahead_adder
from shifter import barrel_shifter
from alu import alu_circuit, run_alu, ADD, SUB, AND, OR, XOR, SLL, SRL, SRA, SLT, SLTU
from multiplier import shift_add, multiplier_circuit, multiply

ok = True
def test(name, cond):
    global ok
    print("PASS" if cond else "FAIL", name)
    ok &= bool(cond)

def safe(f):
    try: f(); return True
    except AssertionError as e: print(e); return False

random.seed(1)
def rnd(n): return random.getrandbits(n)
EDGE = lambda n: [0, 1, 2, (1 << n) - 1, (1 << n) - 2, 1 << (n - 1), (1 << (n - 1)) - 1]

# gates.py、compose.py、modules.py、timing.py 复制自上一小节，必须与那里的版本一致
prev = "../../1-门电路与组合逻辑/code"
if os.path.isdir(prev):
    test("从上一小节复制的模拟器文件没有改动", all(
        open(f).read() == open(f"{prev}/{f}").read() for f in ("gates.py", "compose.py", "modules.py", "timing.py")))

# 补码与位的转换
test("位的转换", to_bits(11, 4) == [1, 1, 0, 1] and from_bits([1, 1, 0, 1]) == 11 and to_bits(-1, 4) == [1, 1, 1, 1])
test("补码的解释", [signed(x, 4) for x in (0, 7, 8, 15)] == [0, 7, -8, -1])

# 半加器与全加器
c = Circuit("a", "b"); s, co = half_adder(c, "a", "b"); c.outputs += [s, co]
test("半加器", safe(lambda: check(c, lambda a, b: ((a + b) % 2, (a + b) // 2))) and c.size() == 5)
c = Circuit("a", "b", "cin"); s, co = full_adder(c, "a", "b", "cin"); c.outputs += [s, co]
test("全加器", safe(lambda: check(c, lambda a, b, k: ((a + b + k) % 2, (a + b + k) // 2))) and c.size() == 9)
# adder.typ 画的全加器网表：g3 是第一个半加器的和，g8 是进位
test("全加器的网表", c.outputs == ["g7", "g8"] and c.gates == {
    "g0": ("nand", ["a", "b"]), "g1": ("nand", ["a", "g0"]), "g2": ("nand", ["b", "g0"]),
    "g3": ("nand", ["g1", "g2"]), "g4": ("nand", ["g3", "cin"]), "g5": ("nand", ["g3", "g4"]),
    "g6": ("nand", ["cin", "g4"]), "g7": ("nand", ["g5", "g6"]), "g8": ("nand", ["g0", "g4"])})

# 行波进位加法器：小位宽穷举，32 位随机加边界值
for n in (1, 2, 3, 4):
    c = adder_circuit(n)
    test(f"{n} 位行波进位加法器（穷举）", all(
        add(c, n, a, b, k) == ((a + b + k) % 2 ** n, (a + b + k) >> n)
        for a, b, k in product(range(2 ** n), range(2 ** n), (0, 1))) and c.size() == 9 * n)
c32 = adder_circuit(32)
vals = EDGE(32) + [rnd(32) for _ in range(300)]
test("32 位行波进位加法器", all(
    add(c32, 32, a, b, k) == ((a + b + k) % 2 ** 32, (a + b + k) >> 32)
    for a in vals[:12] + vals[-60:] for b in vals[:12] + vals[-60:] for k in (0, 1)))

# 减法器：同一个加法器，sub 为 1
def addsub_circuit(n, adder=ripple_adder):
    c = Circuit(*[f"a{i}" for i in range(n)], *[f"b{i}" for i in range(n)], "sub")
    sums, carries = addsub(c, c.inputs[:n], c.inputs[n:2 * n], "sub", adder)
    c.outputs += sums + list(flags(c, sums, carries))
    return c
def run_addsub(c, n, a, b, sub):
    out = c(*to_bits(a, n), *to_bits(b, n), sub)
    return from_bits(out[:n]), out[n:]
def check_addsub(n, pairs, adder):
    c = addsub_circuit(n, adder)
    for a, b in pairs:
        for sub in (0, 1):
            r, (z, neg, v, cy) = run_addsub(c, n, a, b, sub)
            exact = signed(a, n) - signed(b, n) if sub else signed(a, n) + signed(b, n)
            want = (a - b if sub else a + b) % 2 ** n
            if (r, z, neg) != (want, int(want == 0), want >> (n - 1)): return False
            if v != int(not -2 ** (n - 1) <= exact < 2 ** (n - 1)): return False   # 溢出：精确结果放不进 n 位补码
            if sub and cy != int(a >= b): return False                              # 减法的进位表示没有借位
    return True
test("4 位加减法器的结果与标志位（穷举）", check_addsub(4, product(range(16), repeat=2), ripple_adder))
pairs = [(a, b) for a in EDGE(32) for b in EDGE(32)] + [(rnd(32), rnd(32)) for _ in range(400)]
test("32 位加减法器的结果与标志位", check_addsub(32, pairs, ripple_adder))
test("减法的例子：3 减 5 得到补码 14，即 -2", run_addsub(addsub_circuit(4), 4, 3, 5, 1)[0] == 14 and signed(14, 4) == -2)

# 先行进位
c = Circuit("G0", "G1", "G2", "G3", "P0", "P1", "P2", "P3", "c0")
c.outputs += carry_unit(c, c.inputs[:4], c.inputs[4:8], "c0")
def carry_spec(g0, g1, g2, g3, p0, p1, p2, p3, c0):
    out, k = [], c0
    for g, p in zip((g0, g1, g2, g3), (p0, p1, p2, p3)):
        k = g | (p & k); out.append(k)
    return tuple(out)
test("四位先行进位单元与逐位递推一致", safe(lambda: check(c, carry_spec)) and depth(c) == 2)
for n in (1, 3, 4, 5, 6):
    c = adder_circuit(n, lookahead_adder)
    test(f"{n} 位先行进位加法器（穷举）", all(
        add(c, n, a, b, k) == ((a + b + k) % 2 ** n, (a + b + k) >> n)
        for a, b, k in product(range(2 ** n), range(2 ** n), (0, 1))))
for n in (8, 9, 16, 32, 64):
    c = adder_circuit(n, lookahead_adder)
    vals = EDGE(n) + [rnd(n) for _ in range(80)]
    test(f"{n} 位分组先行进位加法器", all(
        add(c, n, a, b, k) == ((a + b + k) % 2 ** n, (a + b + k) >> n)
        for a in vals for b in vals[::3] for k in (0, 1)))
# 同一个电路里放两种加法器，接同样的输入，逐根比较它们的进位线
c = Circuit(*[f"a{i}" for i in range(16)], *[f"b{i}" for i in range(16)], "cin")
_, rc = ripple_adder(c, c.inputs[:16], c.inputs[16:32], "cin")
_, lc = lookahead_adder(c, c.inputs[:16], c.inputs[16:32], "cin")
c.outputs += rc + lc
test("先行进位求出的每一个进位都与行波进位的相同", all(
    (lambda out: out[:17] == out[17:])(c(*to_bits(a, 16), *to_bits(b, 16), k))
    for a, b, k in [(rnd(16), rnd(16), rnd(1)) for _ in range(300)] + [(0xFFFF, 0, 1), (0x7FFF, 1, 0)]))
test("32 位先行进位的加减法器", check_addsub(32, pairs[:150], lookahead_adder))

# 延迟对比，也是 delay.typ 里画的数据
rows = {n: (depth(adder_circuit(n)), depth(adder_circuit(n, lookahead_adder))) for n in (4, 8, 16, 32, 64)}
test("行波进位每一位增加 2 级", all(rows[n][0] == 2 * n + 4 for n in rows))
typ = open("../fig/delay.typ").read() if os.path.exists("../fig/delay.typ") else ""
drawn = {int(n): (int(r), int(l)) for n, r, l in re.findall(r"\((\d+), (\d+), (\d+)\)", typ)}
test("柱状图中的数据与测得的级数一致", drawn == rows)
test("32 位时先行进位的级数不到行波进位的四分之一", rows[32][1] * 4 < rows[32][0])
cp = critical_path(c32)
test("32 位行波进位的关键路径从 a0 或 b0 或 cin 出发，经过全部进位", cp[0] in ("a0", "b0", "cin") and len(cp) == depth(c32) + 1)

# 桶形移位器
def shifter_circuit(n):
    k = n.bit_length() - 1
    c = Circuit(*[f"x{i}" for i in range(n)], *[f"s{i}" for i in range(k)], "left", "arith")
    c.outputs += barrel_shifter(c, c.inputs[:n], c.inputs[n:n + k], "left", "arith")
    return c
def shift_spec(x, s, op, n):
    if op == "sll": return (x << s) % 2 ** n
    if op == "srl": return x >> s
    return (signed(x, n) >> s) % 2 ** n
FLAGS = {"sll": (1, 0), "srl": (0, 0), "sra": (0, 1)}
c = shifter_circuit(8)
test("8 位桶形移位器（穷举）", all(
    from_bits(c(*to_bits(x, 8), *to_bits(s, 3), *FLAGS[op])) == shift_spec(x, s, op, 8)
    for x in range(256) for s in range(8) for op in FLAGS))
c = shifter_circuit(32)
test("32 位桶形移位器", all(
    from_bits(c(*to_bits(x, 32), *to_bits(s, 5), *FLAGS[op])) == shift_spec(x, s, op, 32)
    for x in EDGE(32) + [rnd(32) for _ in range(60)] for s in range(32) for op in FLAGS))
test("移位器的级数随位宽对数增长", [depth(shifter_circuit(n)) for n in (8, 16, 32)] == [11, 13, 15])

# ALU
def alu_spec(a, b, op, n):
    m, sa, sb = 2 ** n, signed(a, n), signed(b, n)
    sh = b % n
    return {ADD: (a + b) % m, SUB: (a - b) % m, AND: a & b, OR: a | b, XOR: a ^ b,
            SLL: (a << sh) % m, SRL: a >> sh, SRA: (sa >> sh) % m,
            SLT: int(sa < sb), SLTU: int(a < b)}[op]
def zero_spec(a, b, op, n):
    """零标志位是加减法器的结果是否为零；slt 和 sltu 也是先做减法。"""
    return int(((a - b) if op in (SUB, SLT, SLTU) else (a + b)) % 2 ** n == 0)
ops = (ADD, SUB, AND, OR, XOR, SLL, SRL, SRA, SLT, SLTU)
c = alu_circuit(4)
test("4 位 ALU 的全部运算（穷举）", all(
    run_alu(c, 4, a, b, op) == (alu_spec(a, b, op, 4), zero_spec(a, b, op, 4))
    for a, b, op in product(range(16), range(16), ops)))
c = alu_circuit(8)
test("8 位 ALU", all(run_alu(c, 8, a, b, op)[0] == alu_spec(a, b, op, 8)
                     for op in ops for a, b in [(rnd(8), rnd(8)) for _ in range(150)] + [(a, b) for a in EDGE(8) for b in EDGE(8)]))
c = alu_circuit(32)
test("32 位 ALU", all(
    run_alu(c, 32, a, b, op) == (alu_spec(a, b, op, 32), zero_spec(a, b, op, 32))
    for op in ops for a, b in [(rnd(32), rnd(32)) for _ in range(200)] + [(a, b) for a in EDGE(32) for b in EDGE(32)]))
test("ALU 的比较：-1 小于 1，但作为无符号数 0xFFFFFFFF 大于 1",
     run_alu(c, 32, 2 ** 32 - 1, 1, SLT)[0] == 1 and run_alu(c, 32, 2 ** 32 - 1, 1, SLTU)[0] == 0)
test("ALU 的零标志位可以代替相等比较", all(run_alu(c, 32, a, b, SUB)[1] == int(a == b) for a, b in [(5, 5), (5, 6), (0, 2 ** 31)]))

# 乘法器
test("移位相加算法", all(shift_add(a, b, 6) == a * b for a in range(64) for b in range(64)))
for n in (1, 2, 3, 4, 5):
    c = multiplier_circuit(n)
    test(f"{n} 位阵列乘法器（穷举）", all(multiply(c, n, a, b) == a * b for a in range(2 ** n) for b in range(2 ** n)))
c = multiplier_circuit(8)
test("8 位阵列乘法器", all(multiply(c, 8, a, b) == a * b for a in EDGE(8) for b in EDGE(8)) and
     all(multiply(c, 8, a, b) == a * b for a, b in [(rnd(8), rnd(8)) for _ in range(500)]))
c = multiplier_circuit(16)
test("16 位阵列乘法器", all(multiply(c, 16, a, b) == a * b for a, b in [(rnd(16), rnd(16)) for _ in range(150)] + [(0xFFFF, 0xFFFF), (0x8000, 2)]))

# 正文里 ```text 块给出的运行结果，必须是 demo.py 的真实输出
import subprocess
demo = subprocess.run([sys.executable, "demo.py"], capture_output=True, text=True, check=True).stdout.split("\n")
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md): continue
    for blk in re.findall(r"```text\n(.*?)\n```", open(md).read(), re.S):
        for line in blk.split("\n"):
            if line not in demo:
                ok = False
                print("FAIL", md, "里的运行结果不是 demo.py 的输出：", line)

# 正文和幻灯片里的每一段 Python 代码，必须逐字出现在某个代码文件中
srcs = [open(f).read() for f in glob.glob("*.py")]
# 幻灯片上的代码可以去掉行尾注释，所以也和去掉行尾注释的版本比较
srcs += [re.sub(r"(\S)[ \t]+#.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md): continue
    for blk in re.findall(r"```python\n(.*?)\n```", open(md).read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
