"""极简 RISC-V 编码器，只支持本小节用到的指令，用来生成测试程序。"""
def R(f7, rs2, rs1, f3, rd, op): return f7 << 25 | rs2 << 20 | rs1 << 15 | f3 << 12 | rd << 7 | op
def I(imm, rs1, f3, rd, op): return (imm & 0xfff) << 20 | rs1 << 15 | f3 << 12 | rd << 7 | op
def S(imm, rs2, rs1, f3, op):
    imm &= 0xfff
    return (imm >> 5) << 25 | rs2 << 20 | rs1 << 15 | f3 << 12 | (imm & 31) << 7 | op
def B(imm, rs2, rs1, f3, op):
    assert imm % 2 == 0; imm &= 0x1fff
    return ((imm >> 12) & 1) << 31 | ((imm >> 5) & 0x3f) << 25 | rs2 << 20 | rs1 << 15 | f3 << 12 \
        | ((imm >> 1) & 0xf) << 8 | ((imm >> 11) & 1) << 7 | op
def J(imm, rd, op):
    assert imm % 2 == 0; imm &= 0x1fffff
    return ((imm >> 20) & 1) << 31 | ((imm >> 1) & 0x3ff) << 21 | ((imm >> 11) & 1) << 20 \
        | ((imm >> 12) & 0xff) << 12 | rd << 7 | op
add  = lambda rd, a, b: R(0, b, a, 0, rd, 0x33)
sub  = lambda rd, a, b: R(0x20, b, a, 0, rd, 0x33)
addi = lambda rd, a, imm: I(imm, a, 0, rd, 0x13)
lw   = lambda rd, imm, a: I(imm, a, 2, rd, 0x03)
sw   = lambda b, imm, a: S(imm, b, a, 2, 0x23)
beq  = lambda a, b, off: B(off, b, a, 0, 0x63)
jal  = lambda rd, off: J(off, rd, 0x6f)
csrrw = lambda rd, csr, rs1: I(csr, rs1, 1, rd, 0x73)
ecall, mret = 0x00000073, 0x30200073

# 与公认编码核对
assert add(3, 1, 2) == 0x002081b3
assert addi(1, 0, 5) == 0x00500093
assert sw(3, 8, 0) == 0x00302423 and lw(4, 8, 0) == 0x00802203
assert beq(4, 3, 8) == 0x00320463
assert jal(1, 8) == 0x008000ef and jal(0, -4) == 0xffdff06f
assert beq(0, 0, -8) == 0xfe000ce3
assert sub(3, 1, 2) == 0x402081b3
assert csrrw(0, 0x305, 5) == 0x30529073
assert sw(1, -4, 2) == 0xfe112e23

# ---------------------------------------------------------------------------
# 本小节新增的指令：bne、blt、bge 和 jalr，以及一个带标号的文本汇编器。
bne  = lambda a, b, off: B(off, b, a, 1, 0x63)
blt  = lambda a, b, off: B(off, b, a, 4, 0x63)
bge  = lambda a, b, off: B(off, b, a, 5, 0x63)
jalr = lambda rd, a, imm: I(imm, a, 0, rd, 0x67)
assert bne(1, 2, 8) == 0x00209463 and blt(1, 2, 8) == 0x0020c463 and bge(1, 2, 8) == 0x0020d463
assert jalr(0, 1, 0) == 0x00008067 and jalr(1, 5, 0) == 0x000280e7

ABI = {"zero": 0, "ra": 1, "sp": 2, **{f"t{i}": 5 + i for i in range(3)}, "s0": 8, "s1": 9,
       **{f"a{i}": 10 + i for i in range(8)}, **{f"s{i}": 16 + i for i in range(2, 12)},
       **{f"t{i}": 25 + i for i in range(3, 7)}}

def reg(s):
    s = s.strip()
    return int(s[1:]) if s[0] == "x" and s[1:].isdigit() else ABI[s]

def assemble(src):
    """把文本汇编程序翻译成机器码列表。支持标号、注释（#）和 j、call、ret、nop 四条伪指令。"""
    lines, labels = [], {}
    for raw in src.split("\n"):
        line = raw.split("#")[0].strip()
        while ":" in line:
            name, line = line.split(":", 1)
            labels[name.strip()] = 4 * len(lines)
            line = line.strip()
        if line:
            op, _, rest = line.partition(" ")
            lines.append((op, [a.strip() for a in rest.split(",")] if rest.strip() else []))
    out = []
    for i, (op, a) in enumerate(lines):
        here = 4 * i
        off = lambda s: labels[s] - here if s in labels else int(s)
        mem = lambda s: (int(s.split("(")[0] or 0), reg(s.split("(")[1].rstrip(")")))
        if op == "nop": out.append(addi(0, 0, 0))
        elif op == "j": out.append(jal(0, off(a[0])))
        elif op == "call": out.append(jal(1, off(a[0])))
        elif op == "ret": out.append(jalr(0, 1, 0))
        elif op in ("add", "sub"): out.append(globals()[op](reg(a[0]), reg(a[1]), reg(a[2])))
        elif op == "addi": out.append(addi(reg(a[0]), reg(a[1]), int(a[2])))
        elif op == "lw": out.append(lw(reg(a[0]), *mem(a[1])))
        elif op == "sw": m = mem(a[1]); out.append(sw(reg(a[0]), m[0], m[1]))
        elif op in ("beq", "bne", "blt", "bge"):
            out.append(globals()[op](reg(a[0]), reg(a[1]), off(a[2])))
        elif op == "jal": out.append(jal(reg(a[0]), off(a[1])))
        elif op == "jalr": out.append(jalr(reg(a[0]), reg(a[1]), int(a[2])))
        else: raise ValueError(op)
    return out
