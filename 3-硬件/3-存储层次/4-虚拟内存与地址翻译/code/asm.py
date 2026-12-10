"""极简 RISC-V 汇编器，只支持本小节用到的指令，支持标号，用来生成测试程序和页表。"""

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

OPS = {
    "add":   lambda rd, a, b: R(0, b, a, 0, rd, 0x33),
    "sub":   lambda rd, a, b: R(0x20, b, a, 0, rd, 0x33),
    "addi":  lambda rd, a, imm: I(imm, a, 0, rd, 0x13),
    "lw":    lambda rd, imm, a: I(imm, a, 2, rd, 0x03),
    "sw":    lambda b, imm, a: S(imm, b, a, 2, 0x23),
    "csrrw": lambda rd, csr, rs1: I(csr, rs1, 1, rd, 0x73),
}
ecall, mret, sfence_vma_all = 0x00000073, 0x30200073, 0x12000073
def sfence_vma(rs1=0, rs2=0): return R(0x09, rs2, rs1, 0, 0, 0x73)

# 与公认编码核对
assert OPS["add"](3, 1, 2) == 0x002081b3 and OPS["sub"](3, 1, 2) == 0x402081b3
assert OPS["addi"](1, 0, 5) == 0x00500093
assert OPS["sw"](3, 8, 0) == 0x00302423 and OPS["lw"](4, 8, 0) == 0x00802203
assert B(8, 3, 4, 0, 0x63) == 0x00320463 and B(-8, 0, 0, 0, 0x63) == 0xfe000ce3
assert J(8, 1, 0x6f) == 0x008000ef and J(-4, 0, 0x6f) == 0xffdff06f
assert OPS["csrrw"](0, 0x305, 5) == 0x30529073
assert sfence_vma() == sfence_vma_all

class Asm:
    """按顺序记录指令，beq 和 jal 的目标可以写标号，assemble 时再解析。"""
    def __init__(self): self.items = []; self.labels = {}
    def label(self, name): self.labels[name] = len(self.items); return self
    def raw(self, w): self.items.append(("raw", w)); return self
    def beq(self, a, b, tgt): self.items.append(("beq", a, b, tgt)); return self
    def jal(self, rd, tgt): self.items.append(("jal", rd, tgt)); return self
    def li(self, rd, v):
        """把常数装入 rd。机器没有 lui，所以从最高位开始逐位“加倍再加 1”。"""
        assert v >= 0
        if v < 2048: return self.op("addi", rd, 0, v)
        bits = bin(v)[2:]
        self.op("addi", rd, 0, 1)
        for b in bits[1:]:
            self.op("add", rd, rd, rd)
            if b == "1": self.op("addi", rd, rd, 1)
        return self
    def op(self, name, *args): self.items.append(("raw", OPS[name](*args))); return self
    def halt(self): self.label("_halt"); return self.jal(0, "_halt")
    def __getattr__(self, name):
        if name in OPS: return lambda *a: self.op(name, *a)
        raise AttributeError(name)
    def assemble(self, base=0):
        out = []
        for i, it in enumerate(self.items):
            if it[0] == "raw": out.append(it[1])
            elif it[0] == "beq": out.append(B((self.labels[it[3]] - i) * 4, it[2], it[1], 0, 0x63))
            else: out.append(J((self.labels[it[2]] - i) * 4, it[1], 0x6f))
        return out

def image(parts):
    """parts 是 {物理地址: 字的列表} 或 {物理地址: Asm}，返回镜像文件的文本。"""
    lines = []
    for addr, ws in sorted(parts.items()):
        ws = ws.assemble() if isinstance(ws, Asm) else ws
        lines += [f"{addr + 4 * i:x} {w & 0xffffffff:x}" for i, w in enumerate(ws)]
    return "\n".join(lines) + "\n"
