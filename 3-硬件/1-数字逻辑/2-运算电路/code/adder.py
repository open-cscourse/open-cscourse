from compose import not_
from bits import to_bits, from_bits
from gates import Circuit

def half_adder_n(c, a, b):
    """半加器，返回和 s 以及进位的反相 nc。
    nand(a, b) 正好是进位的反相，异或的第一个门
    也要用它，所以两者共用。"""
    nc = c.nand(a, b)
    s = c.nand(c.nand(a, nc), c.nand(b, nc))
    return s, nc

def half_adder(c, a, b):
    """半加器，返回和 s 与进位，共 5 个与非门。"""
    s, nc = half_adder_n(c, a, b)
    return s, not_(c, nc)

def full_adder(c, a, b, cin):
    """全加器由两个半加器串成。两个进位至多有一个为 1，
    所以 cout 是它们的或，也就是它们反相的与非。"""
    s1, n1 = half_adder_n(c, a, b)
    s, n2 = half_adder_n(c, s1, cin)
    return s, c.nand(n1, n2)

def ripple_adder(c, xs, ys, cin):
    """行波进位加法器。xs、ys 是等宽的线列表，最低位在前。
    返回和的线列表与进位的线列表：carries[i] 是进入
    第 i 位的进位，carries[n] 是最高位向外的进位。"""
    carries = [cin]
    sums = []
    for x, y in zip(xs, ys):
        s, cout = full_adder(c, x, y, carries[-1])
        sums.append(s)
        carries.append(cout)
    return sums, carries

def adder_circuit(n, adder=ripple_adder):
    """生成 n 位加法器的电路。输入依次是 a0..a(n-1)、
    b0..b(n-1) 和 cin，输出是 n 个和位与最后的进位。"""
    c = Circuit(*[f"a{i}" for i in range(n)],
                *[f"b{i}" for i in range(n)], "cin")
    sums, carries = adder(c, c.inputs[:n], c.inputs[n:2 * n], "cin")
    c.outputs += sums + [carries[n]]
    return c

def add(c, n, a, b, cin=0):
    """用电路 c 计算两个 n 位无符号数之和，返回 (和, 进位)。"""
    out = c(*to_bits(a, n), *to_bits(b, n), cin)
    return from_bits(out[:n]), out[n]
