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
# amoadd.w rd, rs2, (rs1)：操作码 0x2f，funct3 为 2 表示按字，funct5 为 0 表示加法，aq 和 rl 位都取 0
amoadd = lambda rd, rs2, rs1: R(0, rs2, rs1, 2, rd, 0x2f)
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
assert amoadd(10, 11, 12) == 0x00b6252f      # amoadd.w a0, a1, (a2)
