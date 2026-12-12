"""极简编码器，生成本小节的测试程序。前半是 RISC-V 子集，后半是玩具指令集 tCISC。"""
# RISC-V 的六种指令格式。每个函数把各字段拼成一个 32 位的机器码。
def R(f7, rs2, rs1, f3, rd, op): return f7 << 25 | rs2 << 20 | rs1 << 15 | f3 << 12 | rd << 7 | op
def I(imm, rs1, f3, rd, op): return (imm & 0xfff) << 20 | rs1 << 15 | f3 << 12 | rd << 7 | op
def S(imm, rs2, rs1, f3, op):
    imm &= 0xfff
    return (imm >> 5) << 25 | rs2 << 20 | rs1 << 15 | f3 << 12 | (imm & 31) << 7 | op
def B(imm, rs2, rs1, f3, op):
    assert imm % 2 == 0; imm &= 0x1fff
    return ((imm >> 12) & 1) << 31 | ((imm >> 5) & 0x3f) << 25 | rs2 << 20 | rs1 << 15 | f3 << 12 \
        | ((imm >> 1) & 0xf) << 8 | ((imm >> 11) & 1) << 7 | op
def U(imm, rd, op): return (imm & 0xfffff) << 12 | rd << 7 | op
def J(imm, rd, op):
    assert imm % 2 == 0; imm &= 0x1fffff
    return ((imm >> 20) & 1) << 31 | ((imm >> 1) & 0x3ff) << 21 | ((imm >> 11) & 1) << 20 \
        | ((imm >> 12) & 0xff) << 12 | rd << 7 | op
add   = lambda rd, a, b: R(0, b, a, 0, rd, 0x33)
sub   = lambda rd, a, b: R(0x20, b, a, 0, rd, 0x33)
addi  = lambda rd, a, imm: I(imm, a, 0, rd, 0x13)
lui   = lambda rd, imm: U(imm, rd, 0x37)
auipc = lambda rd, imm: U(imm, rd, 0x17)
lw    = lambda rd, imm, a: I(imm, a, 2, rd, 0x03)
sw    = lambda b, imm, a: S(imm, b, a, 2, 0x23)
beq   = lambda a, b, off: B(off, b, a, 0, 0x63)
bne   = lambda a, b, off: B(off, b, a, 1, 0x63)
jal   = lambda rd, off: J(off, rd, 0x6f)
NOP = addi(0, 0, 0)
BAD = 0x0000000b          # 操作码 0x0b 留给自定义扩展，本模拟器没有实现，取它作非法指令
DATA, ARRAY = 0x300, 0x1800        # 结果存放的地址，以及待求和的数组的首地址

def li(rd, v):
    """把一个 32 位常数装进寄存器。低 12 位按补码解释，所以它为负时高 20 位要先加 1。"""
    lo = v & 0xfff
    hi = (v - (lo - 0x1000 if lo & 0x800 else lo)) >> 12
    if hi == 0: return [addi(rd, 0, lo)]
    if lo == 0: return [lui(rd, hi)]
    return [lui(rd, hi), addi(rd, rd, lo)]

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
    return [it[0](labels[it[1]] - a) if isinstance(it, tuple) else it for a, it in body]

# tCISC：一套玩具复杂指令集。指令变长，运算指令可以直接带内存操作数，寻址方式有自增和
# 基址加变址加偏移两种，循环由一条“减一再判断”的指令承担。寄存器 r0 到 r7 各 32 位。
TC_LDI, TC_ADDP, TC_ADDX, TC_ST, TC_DBNZ, TC_HALT = 1, 2, 3, 4, 5, 6
def tc_ldi(r, imm): return [TC_LDI, r, imm & 0xff, imm >> 8 & 0xff]          # r = imm16
def tc_addp(r, b): return [TC_ADDP, r << 4 | b]                              # r += M[b]; b += 4
def tc_addx(r, b, i, d):                                                     # r += M[b + i*4 + d]
    return [TC_ADDX, r << 4 | b, i, d & 0xff, d >> 8 & 0xff]
def tc_st(r, b, d): return [TC_ST, r << 4 | b, d & 0xff, d >> 8 & 0xff]      # M[b + d] = r
def tc_dbnz(r, off): return [TC_DBNZ, r, off & 0xff, off >> 8 & 0xff]        # --r; if r != 0 跳转
tc_halt = [TC_HALT]

def tc_assemble(items):
    """汇编一段 tCISC 程序。条目是字节表，字符串定义标签，(f, 标签) 延后到标签确定之后再编。
    返回打包成 32 位小端字的列表，因为 main.c 把程序按字装进存储器。"""
    at, labels, body = 0, {}, []
    for it in items:
        if isinstance(it, str):
            labels[it] = at
        else:
            n = 4 if isinstance(it, tuple) else len(it)      # 延后编码的只有 4 字节的 dbnz
            body.append((at, it)); at += n
    out = []
    for a, it in body:
        out += it[0](labels[it[1]] - a) if isinstance(it, tuple) else it
    while len(out) % 4: out.append(0)
    return [out[i] | out[i + 1] << 8 | out[i + 2] << 16 | out[i + 3] << 24
            for i in range(0, len(out), 4)]

# 与公认编码核对
assert add(3, 1, 2) == 0x002081b3 and sub(3, 1, 2) == 0x402081b3
assert addi(1, 0, 5) == 0x00500093 and NOP == 0x00000013
assert sw(3, 8, 0) == 0x00302423 and lw(4, 8, 0) == 0x00802203
assert beq(4, 3, 8) == 0x00320463 and beq(0, 0, -8) == 0xfe000ce3
assert bne(1, 0, -8) == 0xfe009ce3
assert jal(1, 8) == 0x008000ef and jal(0, -4) == 0xffdff06f
assert lui(5, 0x12345) == 0x123452b7 and auipc(5, 1) == 0x00001297
assert li(10, ARRAY) == [lui(10, 2), addi(10, 10, -0x800)]   # 0x1800 要两条指令才装得进去
