"""各节正文里用到的小例子：python3 demo.py"""
from gates import Circuit
from timing import depth, critical_path
from bits import to_bits, from_bits, signed
from adder import full_adder, adder_circuit, add
from addsub import addsub, flags
from lookahead import lookahead_adder
from shifter import barrel_shifter
from alu import alu_circuit, run_alu, SUB, SLT, SLTU, SRA
from multiplier import shift_add, multiplier_circuit

# 全加器的真值表
c = Circuit("a", "b", "cin")
c.outputs += full_adder(c, "a", "b", "cin")
for (a, b, cin), (s, cout) in c.truth_table():
    print(f"{a} + {b} + {cin} = 进位 {cout}，和 {s}")
print("全加器用了", c.size(), "个门")

# 四位行波进位加法器：11 加 6，以及位宽增大时的门数和最长路径
adder4 = adder_circuit(4)
print("11 + 6 =", add(adder4, 4, 11, 6))
for n in (4, 8, 16, 32):
    c = adder_circuit(n)
    print(f"{n} 位行波进位加法器：{c.size()} 个门，最长路径 {depth(c)} 级")
print("关键路径从", critical_path(c)[0], "出发")

# 补码
print("-5 的四位补码，从高位到低位是", to_bits(-5, 4)[::-1])
print("四位的 1011 按补码解释是", signed(0b1011, 4))

# 四位加减法器，输出和与四个标志位 Z、N、V、C
c = Circuit(*[f"a{i}" for i in range(4)], *[f"b{i}" for i in range(4)], "sub")
sums, carries = addsub(c, c.inputs[:4], c.inputs[4:8], "sub")
c.outputs += sums + list(flags(c, sums, carries))
for a, b, sub in ((3, 5, 1), (7, 1, 0), (5, 3, 1)):
    out = c(*to_bits(a, 4), *to_bits(b, 4), sub)
    r = from_bits(out[:4])
    print(f"{a} {'-' if sub else '+'} {b}：结果 {r}，补码 {signed(r, 4)}，ZNVC {out[4:]}")

# 两种加法器的门数和最长路径
for n in (4, 8, 16, 32, 64):
    r, k = adder_circuit(n), adder_circuit(n, lookahead_adder)
    print(f"{n} 位：行波进位 {depth(r)} 级 {r.size()} 门，"
          f"先行进位 {depth(k)} 级 {k.size()} 门")

# 32 位桶形移位器
c = Circuit(*[f"x{i}" for i in range(32)], *[f"s{i}" for i in range(5)], "left", "arith")
c.outputs += barrel_shifter(c, c.inputs[:32], c.inputs[32:37], "left", "arith")
print(f"32 位桶形移位器：{c.size()} 个门，最长路径 {depth(c)} 级")

# 32 位 ALU
alu32 = alu_circuit(32)
print(f"32 位 ALU：{alu32.size()} 个门，最长路径 {depth(alu32)} 级")
print("5 - 7 =", signed(run_alu(alu32, 32, 5, 7, SUB)[0], 32))
minus1 = 2 ** 32 - 1                      # -1 的 32 位补码，也是最大的无符号数
print("slt(-1, 1) =", run_alu(alu32, 32, minus1, 1, SLT)[0])
print("sltu(-1, 1) =", run_alu(alu32, 32, minus1, 1, SLTU)[0])
print("-16 算术右移 2 位 =", signed(run_alu(alu32, 32, 2 ** 32 - 16, 2, SRA)[0], 32))

# 乘法
print("13 * 11 =", shift_add(13, 11, 4))
for n in (8, 16, 32):
    c = multiplier_circuit(n)
    print(f"{n} 位阵列乘法器：{c.size()} 个门，最长路径 {depth(c)} 级")
