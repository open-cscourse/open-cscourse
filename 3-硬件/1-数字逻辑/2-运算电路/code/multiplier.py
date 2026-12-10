from gates import Circuit
from compose import and_
from adder import ripple_adder
from bits import to_bits, from_bits

def shift_add(a, b, n):
    """移位相加。两个 n 位无符号数的乘积有 2n 位。和竖式
    一样，乘数 b 的第 i 位为 1，就把 a 左移 i 位加进乘积。"""
    product = 0
    for i in range(n):
        if (b >> i) & 1:
            product += a << i
    return product

def array_multiplier(c, xs, ys):
    """阵列乘法器，把 shift_add 的每一轮展开成一行硬件。
    第 i 行让 xs 的每一位与 ys 的第 i 位相与得到部分积，
    再用 n 位加法器把它加进累加的结果。每加完一行，结果
    的最低位不再变化，成为乘积的一位。返回 2n 位的乘积。"""
    n = len(xs)
    zero = c.nand()
    acc = [and_(c, x, ys[0]) for x in xs]  # 第 0 行只有部分积本身
    product = [acc[0]]
    acc = acc[1:] + [zero]
    for i in range(1, n):
        row = [and_(c, x, ys[i]) for x in xs]
        sums, carries = ripple_adder(c, acc, row, zero)
        product.append(sums[0])
        acc = sums[1:] + [carries[n]]
    return product + acc

def multiplier_circuit(n):
    """n 位阵列乘法器的电路，输入 a、b，输出 2n 位乘积。"""
    c = Circuit(*[f"a{i}" for i in range(n)],
                *[f"b{i}" for i in range(n)])
    c.outputs += array_multiplier(c, c.inputs[:n], c.inputs[n:])
    return c

def multiply(c, n, a, b):
    """用电路 c 计算两个 n 位无符号数的乘积。"""
    return from_bits(c(*to_bits(a, n), *to_bits(b, n)))
