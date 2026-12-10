# 本小节的数都用一组线表示，下标 0 的线是最低位。
# 上一小节的译码器把下标 0 当作最高位，那是编号的写法；
# 做算术时让低位在前更自然。

def to_bits(x, n):
    """把整数 x 取模 2 的 n 次方，写成 n 个比特，最低位在前。"""
    return [(x >> i) & 1 for i in range(n)]

def from_bits(bits):
    """to_bits 的逆运算，把比特当作无符号数。"""
    return sum(b << i for i, b in enumerate(bits))

def signed(x, n):
    """把 n 位的无符号数 x 按补码解释，返回有符号整数。"""
    return x - (1 << n) if x >> (n - 1) else x
