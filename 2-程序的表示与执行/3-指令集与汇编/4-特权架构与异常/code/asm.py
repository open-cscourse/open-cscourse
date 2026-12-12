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
bne  = lambda a, b, off: B(off, b, a, 1, 0x63)
jal  = lambda rd, off: J(off, rd, 0x6f)
# 三条读改写 CSR 的指令，funct3 分别是 1、2、3
csrrw = lambda rd, csr, rs1: I(csr, rs1, 1, rd, 0x73)
csrrs = lambda rd, csr, rs1: I(csr, rs1, 2, rd, 0x73)
csrrc = lambda rd, csr, rs1: I(csr, rs1, 3, rd, 0x73)
# 整条指令都是固定编码的几条：环境调用、断点、从陷入返回、内存屏障
ecall, ebreak, mret, fence = 0x00000073, 0x00100073, 0x30200073, 0x0ff0000f
NOP = addi(0, 0, 0)
# 控制状态寄存器的地址
MSTATUS, MIE_CSR, MTVEC, MEPC, MCAUSE, MIP_CSR, MHARTID = \
    0x300, 0x304, 0x305, 0x341, 0x342, 0x344, 0xf14
BAD = 0x0000000b          # 操作码 0x0b 留给自定义扩展，本模拟器没有实现，取它作非法指令

def org(a): return ("org", a)

def assemble(items):
    """汇编一段带标签的程序。字符串定义一个标签，org(地址) 用 nop 填到该地址，
    (f, 标签) 等标签的地址定下来之后再调用 f(相对偏移)，其余条目是已经编好的机器码。"""
    at, labels, body = 0, {}, []
    for it in items:
        if isinstance(it, str):
            labels[it] = at
        elif isinstance(it, tuple) and it[0] == "org":
            while at < it[1]:
                body.append((at, NOP)); at += 4
        else:
            body.append((at, it)); at += 4
    out = []
    for a, it in body:
        out.append(it[0](labels[it[1]] - a) if isinstance(it, tuple) else it)
    return out

# 与公认编码核对
assert add(3, 1, 2) == 0x002081b3 and sub(3, 1, 2) == 0x402081b3
assert addi(1, 0, 5) == 0x00500093 and NOP == 0x00000013
assert sw(3, 8, 0) == 0x00302423 and lw(4, 8, 0) == 0x00802203
assert beq(4, 3, 8) == 0x00320463 and beq(0, 0, -8) == 0xfe000ce3
assert bne(1, 0, -8) == 0xfe009ce3
assert jal(1, 8) == 0x008000ef and jal(0, -4) == 0xffdff06f
assert csrrw(0, MTVEC, 5) == 0x30529073 and csrrs(5, MCAUSE, 0) == 0x342022f3
assert csrrc(0, MSTATUS, 6) == 0x30033073 and csrrs(0, MSTATUS, 6) == 0x30032073
