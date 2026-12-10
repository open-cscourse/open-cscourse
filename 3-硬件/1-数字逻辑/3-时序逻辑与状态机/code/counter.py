from compose import not_, and_, xor_
from register import qnames
from dff import dff

def incrementer(c, bits):
    """加 1。从最低位起，某一位翻转，当且仅当比它低的各位全是 1。
    bits[0] 是最低位，返回和的各位，进位丢掉。"""
    out, carry = [], None
    for i, b in enumerate(bits):
        out.append(not_(c, b) if carry is None else xor_(c, b, carry))
        if i < len(bits) - 1:
            carry = b if carry is None else and_(c, carry, b)
    return out

def counter(c, clk, reset, n, p="cnt"):
    """n 位计数器：每个时钟上升沿加 1，reset 为 1 时清零。返回各位的输出线。"""
    qs = qnames(p, n)
    keep = not_(c, reset)
    for i, d in enumerate(incrementer(c, qs)):
        dff(c, and_(c, d, keep), clk, f"{p}{i}.")
    return qs
