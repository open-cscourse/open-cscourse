from gates import Circuit
from compose import not_, and_, or_, xor_
from modules import mux2, decoder
from addsub import addsub, flags
from lookahead import lookahead_adder
from shifter import barrel_shifter
from bits import to_bits, from_bits

# 运算码 op 是 4 位，下面是它的十种取值
ADD, SUB, AND, OR, XOR, SLL, SRL, SRA, SLT, SLTU = range(10)

def alu(c, a, b, op, adder=lookahead_adder):
    """ALU。a、b 是操作数，op 是运算码，都是最低位在前。
    返回结果的线列表，以及加减法的结果是否为零。
    移位量取 b 的低 log2(n) 位。比较先做减法：有符号数
    看 N 异或 V，无符号数看有没有进位 C。"""
    n = len(a)
    d = decoder(c, op[::-1])              # 独热码：d[i] 为 1 当且仅当 op 等于 i
    sub = or_(c, d[SUB], d[SLT], d[SLTU])
    sums, carries = addsub(c, a, b, sub, adder)
    zero_flag, neg, ovf, carry = flags(c, sums, carries)
    lt = mux2(c, d[SLT], not_(c, carry), xor_(c, neg, ovf))
    shifted = barrel_shifter(c, a, b[:n.bit_length() - 1], d[SLL], d[SRA])
    zero = c.nand()                       # 没有输入的与非门恒为 0
    candidates = [                        # (选择线, 候选结果)
        (or_(c, d[ADD], d[SUB]), sums),
        (d[AND], [and_(c, x, y) for x, y in zip(a, b)]),
        (d[OR],  [or_(c, x, y) for x, y in zip(a, b)]),
        (d[XOR], [xor_(c, x, y) for x, y in zip(a, b)]),
        (or_(c, d[SLL], d[SRL], d[SRA]), shifted),
        (or_(c, d[SLT], d[SLTU]), [lt] + [zero] * (n - 1)),
    ]
    # 积之和：选择线与候选结果相与，再把各个候选相或
    return [c.nand(*[c.nand(s, r[i]) for s, r in candidates])
            for i in range(n)], zero_flag

def alu_circuit(n, adder=lookahead_adder):
    """n 位 ALU 的电路。输入依次是 a、b 和 4 位的 op，
    输出是 n 位结果和零标志位。"""
    c = Circuit(*[f"a{i}" for i in range(n)],
                *[f"b{i}" for i in range(n)],
                *[f"op{i}" for i in range(4)])
    result, z = alu(c, c.inputs[:n], c.inputs[n:2 * n], c.inputs[2 * n:], adder)
    c.outputs += result + [z]
    return c

def run_alu(c, n, a, b, op):
    """用电路 c 计算一次，返回 (结果, 零标志位)。"""
    out = c(*to_bits(a, n), *to_bits(b, n), *to_bits(op, 4))
    return from_bits(out[:n]), out[n]
