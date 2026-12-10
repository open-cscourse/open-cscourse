from compose import xor_
from adder import ripple_adder

def addsub(c, xs, ys, sub, adder=ripple_adder):
    """加减法器，sub 为 0 时算 x + y，为 1 时算 x - y。
    x - y 等于 x 加上 y 按位取反再加 1。y 的每一位与 sub
    异或，在 sub 为 1 时取反；sub 同时接到进位输入，
    补上那个 1。返回值的形式与 adder 相同。"""
    return adder(c, xs, [xor_(c, y, sub) for y in ys], sub)

def flags(c, sums, carries):
    """返回四个标志位：结果为零 Z、结果为负 N、
    有符号溢出 V 和进位 C。两个符号相同的数相加、
    结果符号却不同时发生溢出，这时进入最高位的进位
    与从最高位出去的进位不相等。"""
    n = len(sums)
    z = c.nor(*sums)
    v = xor_(c, carries[n - 1], carries[n])
    return z, sums[n - 1], v, carries[n]
