"""各节正文里用到的小例子：python3 demo.py"""
from gates import Circuit, check
from compose import xor_
from sop import from_table
from simplify import from_table_simplified
from modules import mux2, decoder, equal
from timing import depth, critical_path, trace

# 与非门的真值表
c = Circuit("a", "b")
c.outputs.append(c.nand("a", "b"))
for bits, outs in c.truth_table():
    print(bits, outs)

# 用与非门搭出异或门，并与 Python 的异或运算比较
c = Circuit("a", "b")
c.outputs.append(xor_(c, "a", "b"))
check(c, lambda a, b: (a ^ b,))
print("异或门用了", c.size(), "个与非门")

# 多数表决函数：三个输入中至少有两个为 1 时输出 1。表中第 i 项是输入组合 i 对应的输出。
MAJ = [0, 0, 0, 1, 0, 1, 1, 1]
raw = from_table("abc", MAJ)
small = from_table_simplified("abc", MAJ)
print("化简前", raw.size(), "个门，化简后", small.size(), "个门")

# 二选一选择器、译码器和相等比较器
mux = Circuit("s", "a", "b")
mux.outputs.append(mux2(mux, "s", "a", "b"))
dec = Circuit("s1", "s0")
dec.outputs += decoder(dec, dec.inputs)
eq = Circuit("a1", "a0", "b1", "b0")
eq.outputs.append(equal(eq, eq.inputs[:2], eq.inputs[2:]))
for name, c in (("选择器", mux), ("译码器", dec), ("比较器", eq)):
    print(name, c.size(), "个门，最长路径", depth(c), "级")

# 最长路径，以及 s 由 1 变 0 时输出随时间的变化
print(critical_path(mux))
before, after = dict(s=1, a=1, b=1), dict(s=0, a=1, b=1)
print(trace(mux, before, after, "g3", 4))
