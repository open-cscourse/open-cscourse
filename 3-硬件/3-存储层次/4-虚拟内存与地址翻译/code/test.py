"""编译并测试各阶段的模拟器：python3 test.py"""
import subprocess, os, sys, re, glob, tempfile
from asm import *
os.chdir(os.path.dirname(os.path.abspath(__file__)))

CSR = dict(mstatus=0x300, mtvec=0x305, mepc=0x341, mcause=0x342, mtval=0x343,
           satp=0x180, base=0x7c0, bound=0x7c1, ptbr=0x7c0)
SUM, MPP_S = 1 << 18, 1 << 11          # mstatus 的 SUM 位，以及 MPP 字段取 S 态
KB = 1 << 10; MB = 1 << 20

built = set()
def run(stage, parts, cycles=100000, dump=()):
    exe = f"./{stage}"
    if stage not in built: subprocess.run(["cc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-O1", "-o", exe,
                    f"{stage}.c", "main.c"], check=True); built.add(stage)
    with tempfile.NamedTemporaryFile("w", suffix=".img", dir=".", delete=False) as f:
        f.write(image(parts)); name = f.name
    try:
        out = subprocess.run([exe, str(cycles), name, *[f"m={a:#x}" for a in dump]],
                             capture_output=True, text=True, check=True).stdout.strip()
    finally:
        os.unlink(name)
    return dict(t.split("=") for t in out.split())

def check(title, got, **want):
    bad = {k: (v, got.get(k)) for k, v in want.items()
           if str(v) != got.get(k, "0" if k[0] == "x" else None)}   # 值为 0 的寄存器不会被打印
    print(("PASS" if not bad else "FAIL"), title, bad if bad else "")
    return not bad

def csrw(a, name, v, tmp=29):            # 把常数 v 写入某个 CSR
    return a.li(tmp, v).csrrw(0, CSR[name], tmp)

# M 态的处理程序放在物理地址 0x1000。它读出 mcause 和 mtval；遇到 ecall（mcause 为 8、9 或 11）
# 就转到 ecall 标号处（默认停机）；否则把出错的 mcause 和 mtval 留在 x24、x25，
# 统计到 x20；默认把出错指令跳过后返回，skip 为假时则停机。
def handler(on_ecall=None, skip=True):
    h = Asm()
    h.csrrw(21, CSR["mcause"], 0).csrrw(22, CSR["mtval"], 0)
    for c in (8, 9, 11):
        h.addi(5, 0, c).beq(21, 5, "ecall")
    h.addi(20, 20, 1).add(24, 21, 0).add(25, 22, 0)
    if not skip: h.halt()                # 不跳过出错的指令时直接停机
    h.csrrw(7, CSR["mepc"], 0).addi(7, 7, 4).csrrw(0, CSR["mepc"], 7).raw(mret)
    h.label("ecall")
    if on_ecall: on_ecall(h)
    else: h.halt()
    return h

ok = True

# ---- m0：没有翻译，两个程序共用同一个地址（A 在 0x1000，B 在 0x2000）----
def jump(frm, to): return J(to - frm, 0, 0x6f)
A = Asm().addi(1, 0, 111).sw(1, 1024, 0).raw(jump(0x1008, 0x2000))
A.lw(3, 1024, 0).halt()
B = Asm().addi(2, 0, 222).sw(2, 1024, 0).raw(jump(0x2008, 0x100c))
m0 = {0: [jump(0, 0x1000)], 0x1000: A, 0x2000: B}
ok &= check("m0 两个程序写同一个地址互相覆盖", run("m0", m0, dump=[0x400]),
            x1=111, x2=222, x3=222, **{"M[0x400]": 222})
h = Asm(); csrw(h, "mtvec", 0x1000).li(1, 16 * MB).lw(2, 0, 1).halt()
ok &= check("m0 物理地址越界引发访问异常", run("m0", {0: h, 0x1000: Asm().halt()}),
            mcause=5, mtval=16 * MB)

# ---- m1：基址与界限 ----
def user_prog(val, reg, fault):          # 用户程序从虚拟地址 0 开始，把 val 存到虚拟地址 0x100 再读回
    p = Asm().addi(1, 0, val).sw(1, 0x100, 0).lw(reg, 0x100, 0)
    if fault: p.li(2, 0x5000).lw(11, 0, 2)   # 虚拟地址 0x5000 超出界限 0x4000
    p.raw(ecall)
    return p
def boot_m1(base):                       # M 态：设置处理程序、基址和界限，然后 mret 进入用户态
    b = Asm(); csrw(b, "mtvec", 0x1000); csrw(b, "base", base); csrw(b, "bound", 0x4000)
    csrw(b, "mepc", 0); b.raw(mret)
    return b
def switch(h):                           # 第一次 ecall：换到进程 B；第二次：停机
    h.addi(23, 23, 1).addi(5, 0, 1).beq(23, 5, "next").halt()
    h.label("next"); csrw(h, "base", 0x20000); csrw(h, "mepc", 0); h.raw(mret)
m1 = {0: boot_m1(0x10000), 0x1000: handler(switch),
      0x10000: user_prog(111, 10, True), 0x20000: user_prog(222, 12, False)}
ok &= check("m1 两个进程用同样的虚拟地址，物理地址互不冲突",
            run("m1", m1, dump=[0x10100, 0x20100]),
            x10=111, x12=222, **{"M[0x10100]": 111, "M[0x20100]": 222})
ok &= check("m1 越界访问触发读访问异常", run("m1", m1), x20=1, x24=5, x25=0x5000)
m1b = {0: boot_m1(0x10000), 0x1000: handler(), 0x10000:
       Asm().li(2, 0x4000).sw(0, 0, 2).raw(ecall)}
ok &= check("m1 越界写触发写访问异常", run("m1", m1b), x24=7, x25=0x4000)

# ---- m2：单级页表 ----
# 页表放在物理地址 4 MiB，共 4 MiB（2^20 个页表项）；表项是 (物理页号 << 10) | V。
PT2 = 4 * MB
def pte2(ppn): return ppn << 10 | 1
u2 = Asm().li(2, 0x1000).addi(1, 0, 77).sw(1, 8, 2).lw(10, 8, 2)
u2.li(3, 0x2000).sw(1, 0, 3).lw(11, 0, 3).raw(ecall)    # 虚拟页 2 没有映射
b2 = Asm(); csrw(b2, "mtvec", 0x1000); csrw(b2, "ptbr", PT2 >> 12); csrw(b2, "mepc", 0); b2.raw(mret)
m2 = {0: b2, 0x1000: handler(), 0x50000: u2,
      PT2: [pte2(0x50), pte2(0x60)]}         # 虚拟页 0 映射到物理页 0x50，虚拟页 1 映射到 0x60
g = run("m2", m2, dump=[0x60008])
ok &= check("m2 单级页表翻译读写", g, x10=77, **{"M[0x60008]": 77})
ok &= check("m2 未映射的页触发缺页异常", g, x20=2, x24=13, x25=0x2000)
ok &= check("m2 每次访存都要多读一次页表项", g, walks=37)

# ---- m3：Sv32 两级页表 ----
V, R, W, X, U, G, A_, D_ = 1, 2, 4, 8, 16, 32, 64, 128
class PT:
    """在物理内存中构造 Sv32 页表。root 是根页表的物理地址，pool 是下一张空闲页表的物理地址。"""
    def __init__(self, root, pool): self.root, self.pool, self.w = root, pool, {}
    def pte(self, pa, flags): return (pa >> 12) << 10 | flags
    def map(self, va, pa, flags):                  # 4 KiB 页：叶子在第 0 级
        e1 = self.root + (va >> 22) * 4
        if e1 not in self.w:
            self.w[e1] = self.pte(self.pool, V); self.pool += 4096
        l0 = (self.w[e1] >> 10) << 12
        self.w[l0 + ((va >> 12) & 0x3ff) * 4] = self.pte(pa, flags)
    def super(self, va, pa, flags):                # 4 MiB 超级页：叶子在第 1 级
        self.w[self.root + (va >> 22) * 4] = self.pte(pa, flags)
    def parts(self): return {a: [v] for a, v in self.w.items()}
def satp_val(root, asid=0): return 1 << 31 | asid << 22 | root >> 12
def boot(satp, entry, mstatus=0, extra=None):  # M 态：设置 mtvec、satp、mstatus，然后 mret 到 entry
    b = Asm(); csrw(b, "mtvec", 0x1000); csrw(b, "satp", satp)
    if mstatus: csrw(b, "mstatus", mstatus)
    if extra: extra(b)
    csrw(b, "mepc", entry); b.raw(mret)
    return b
RWXU = V | R | W | X | U | A_ | D_
ROOT = 1 * MB
def setup3():
    pt = PT(ROOT, ROOT + 4096)
    pt.map(0x400000, 0x50000, RWXU)                    # 虚拟页号 (1, 0)
    pt.map(0x801000, 0x60000, RWXU)                    # 虚拟页号 (2, 1)
    return pt
u3 = Asm().li(2, 0x801000).addi(1, 0, 55).sw(1, 4, 2).lw(10, 4, 2).raw(ecall)
pt = setup3()
m3 = {0: boot(satp_val(ROOT), 0x400000), 0x1000: handler(), 0x50000: u3, **pt.parts()}
g = run("m3", m3, dump=[0x60004])
ok &= check("m3 两级页表翻译读写", g, x10=55, **{"M[0x60004]": 55})
ok &= check("m3 每次访存读两次页表项", g, walks=2 * (len(u3.items) + 2))
u3b = Asm().li(2, 0xc00000).lw(10, 0, 2).raw(ecall)    # 根页表项 3 无效
m3b = {**m3, 0x50000: u3b}
ok &= check("m3 第一级页表项无效时缺页", run("m3", m3b), x24=13, x25=0xc00000)
pt.w[ROOT + 4096 + 4096 + 2 * 4] = pt.pte(0x70000, V)  # 第 0 级的表项 R、W、X 全为 0：不是叶子，也没有下一级
u3c = Asm().li(2, 0x802000).lw(10, 0, 2).raw(ecall)
ok &= check("m3 第 0 级页表项不是叶子时缺页", run("m3", {**m3, 0x50000: u3c, **pt.parts()}),
            x24=13, x25=0x802000)

# ---- m4：权限检查与缺页异常 ----
# 虚拟页 0x400（用户代码）、0x401（可读写）、0x402（只读）、0x403（只有监管态可用）、
# 0x404（A 位为 0）、0x405（D 位为 0）、0x406（尚未映射）、0x407（监管态代码）。
def setup4():
    pt = PT(ROOT, ROOT + 4096)
    pt.map(0x400000, 0x50000, V | R | X | U | A_ | D_)
    pt.map(0x401000, 0x60000, V | R | W | U | A_ | D_)
    pt.map(0x402000, 0x61000, V | R | U | A_ | D_)
    pt.map(0x403000, 0x62000, V | R | W | A_ | D_)
    pt.map(0x404000, 0x63000, V | R | W | U | D_)
    pt.map(0x405000, 0x64000, V | R | W | U | A_)
    pt.map(0x407000, 0x57000, V | R | X | A_ | D_)
    return pt
pt4 = setup4()
SEED = {0x60000: [1234], 0x61000: [5678], 0x62000: [777], 0x63000: [4321], 0x64000: [8765]}
def case4(title, prog, entry=0x400000, mstatus=0, skip=True, **want):
    img = {0: boot(satp_val(ROOT), entry, mstatus), 0x1000: handler(skip=skip), **pt4.parts(), **SEED}
    img[0x50000 if entry == 0x400000 else 0x57000] = prog
    return check("m4 " + title, run("m4", img, dump=[0x60008]), **want)
def at(va, body):                         # 先把虚拟地址装入 x2，再执行 body 生成的指令
    p = Asm().li(2, va); body(p); return p.raw(ecall)
ok &= case4("用户态读写可读写页", at(0x401000, lambda p: p.addi(1, 0, 9).sw(1, 8, 2).lw(10, 8, 2)),
            x10=9, x20=0, **{"M[0x60008]": 9})
ok &= case4("用户态读只读页", at(0x402000, lambda p: p.lw(10, 0, 2)), x10=5678, x20=0)
ok &= case4("用户态写只读页触发写缺页", at(0x402000, lambda p: p.sw(0, 0, 2)), x24=15, x25=0x402000)
ok &= case4("用户态读监管页触发读缺页", at(0x403000, lambda p: p.lw(10, 0, 2)), x24=13, x25=0x403000, x10=0)
p5 = Asm().raw(jump(0x400000, 0x401000)).raw(ecall)
ok &= case4("取指的页没有 X 位触发取指缺页", p5, skip=False, x24=12, x25=0x401000)
ok &= case4("A 位为 0 的页读时缺页", at(0x404000, lambda p: p.lw(10, 0, 2)), x24=13, x25=0x404000, x10=0)
ok &= case4("D 位为 0 的页可读", at(0x405000, lambda p: p.lw(10, 0, 2)), x10=8765, x20=0)
ok &= case4("D 位为 0 的页写时缺页", at(0x405000, lambda p: p.sw(0, 0, 2)), x24=15, x25=0x405000)
# 监管态：代码放在非 U 页 0x407000
S_ENTRY = 0x407000
ok &= case4("监管态读用户页，SUM 为 0 时缺页", at(0x401000, lambda p: p.lw(10, 0, 2)), S_ENTRY, MPP_S,
            x24=13, x25=0x401000, x10=0)
ok &= case4("监管态读用户页，SUM 为 1 时允许", at(0x401000, lambda p: p.lw(10, 0, 2)), S_ENTRY, MPP_S | SUM,
            x10=1234, x20=0)
ok &= case4("监管态读监管页", at(0x403000, lambda p: p.lw(10, 0, 2)), S_ENTRY, MPP_S, x10=777, x20=0)
p6 = Asm().raw(jump(0x407000, 0x400000)).raw(ecall)
ok &= case4("监管态不能执行用户页，即使 SUM 为 1", p6, S_ENTRY, MPP_S | SUM, skip=False, x24=12, x25=0x400000)
# 缺页后由处理程序补上映射，再从出错的指令重新执行
dh = Asm().csrrw(22, CSR["mtval"], 0).csrrw(21, CSR["mcause"], 0).addi(5, 0, 8).beq(21, 5, "end")
dh.addi(20, 20, 1).li(30, ROOT + 4096 + (0x406000 >> 12 & 0x3ff) * 4).li(31, pt4.pte(0x65000, V | R | W | U | A_ | D_))
dh.sw(31, 0, 30).raw(mret).label("end").halt()
img = {0: boot(satp_val(ROOT), 0x400000), 0x1000: dh, **pt4.parts(), 0x65000: [31337],
       0x50000: at(0x406000, lambda p: p.lw(10, 0, 2))}
ok &= check("m4 缺页处理程序补上映射后，出错的指令重新执行并成功", run("m4", img), x10=31337, x20=1)

# ---- m5：TLB ----
def sweep_prog(pages, passes, per_page):
    """从虚拟地址 0x800000 起，每个页读 per_page 个字，重复 passes 遍。"""
    p = Asm().li(6, passes).label("outer").li(2, 0x800000).li(3, pages * per_page).li(7, 4096 // per_page)
    p.label("inner").lw(4, 0, 2).add(2, 2, 7).addi(3, 3, -1).beq(3, 0, "next").jal(0, "inner")
    p.label("next").addi(6, 6, -1).beq(6, 0, "end").jal(0, "outer").label("end").raw(ecall)
    return p
def sweep_img(pages, passes, per_page):
    pt = PT(ROOT, ROOT + 4096)
    pt.map(0x400000, 0x50000, V | R | X | U | A_ | D_)
    for i in range(pages): pt.map(0x800000 + i * 4096, 0x200000 + i * 4096, V | R | W | U | A_ | D_)
    return {0: boot(satp_val(ROOT), 0x400000), 0x1000: handler(),
            0x50000: sweep_prog(pages, passes, per_page), **pt.parts()}
def rate(g): return int(g["hits"]) / (int(g["hits"]) + int(g["misses"]))
g = run("m5", sweep_img(4, 1, 16))
ok &= check("m5 每页读 16 个字：每个页只在第一次访问时缺失", g, misses=5, walks=10)
gb = run("m5", sweep_img(4, 12, 1))
ok &= check("m5 工作集 4 页小于 TLB：只有最初的 5 次缺失", gb, misses=5)
gc = run("m5", sweep_img(12, 12, 1))
ok &= check("m5 工作集 12 页大于 TLB：每次读数据都缺失", gc, misses=gc["misses"])
assert int(gc["misses"]) >= 12 * 12 and rate(gc) < rate(gb)
print(f"    命中率 {rate(g):.4f} {rate(gb):.4f} {rate(gc):.4f}")

# 地址空间标识符 ASID：两个进程的虚拟地址相同，切换 satp 时不必冲刷 TLB
def two_spaces(asid_a, asid_b, flush):
    ra, rb = 1 * MB, 2 * MB
    pa_, pb_ = PT(ra, ra + 4096), PT(rb, rb + 4096)
    for p, code, data in ((pa_, 0x50000, 0x60000), (pb_, 0x58000, 0x68000)):
        p.map(0x400000, code, V | R | X | U | A_ | D_); p.map(0x401000, data, V | R | U | A_ | D_)
    def switch(h):                       # 第一次 ecall 切换到进程 B，第二次停机
        h.addi(23, 23, 1).addi(5, 0, 1).beq(23, 5, "next").halt().label("next")
        if flush: h.raw(sfence_vma_all)
        csrw(h, "satp", satp_val(rb, asid_b)); csrw(h, "mepc", 0x400000); h.raw(mret)
    prog = lambda r: Asm().li(2, 0x401000).lw(r, 0, 2).raw(ecall)
    return {0: boot(satp_val(ra, asid_a), 0x400000), 0x1000: handler(switch),
            0x50000: prog(10), 0x58000: prog(12), 0x60000: [111], 0x68000: [222],
            **pa_.parts(), **pb_.parts()}
ok &= check("m5 两个进程的 ASID 不同：不冲刷也各自访问自己的页", run("m5", two_spaces(1, 2, False)), x10=111, x12=222)
ok &= check("m5 ASID 相同又不冲刷：新进程用到旧进程留下的表项", run("m5", two_spaces(1, 1, False)), x10=111, x12=0)
ok &= check("m5 ASID 相同但执行 sfence.vma 之后恢复正常", run("m5", two_spaces(1, 1, True)), x10=111, x12=222)

# TLB 与页表不一致：处理程序改了页表项，没有 sfence.vma 时 CPU 仍然使用旧的翻译
def remap(flush):
    pt = PT(ROOT, ROOT + 4096)
    pt.map(0x400000, 0x50000, V | R | X | U | A_ | D_); pt.map(0x401000, 0x60000, V | R | U | A_ | D_)
    entry = ROOT + 4096 + 1 * 4          # 虚拟页 0x401 的页表项在第一张第 0 级页表的第 1 项
    def fix(h):
        h.addi(23, 23, 1).addi(5, 0, 1).beq(23, 5, "next").halt().label("next")
        h.li(30, entry).li(31, pt.pte(0x68000, V | R | U | A_ | D_)).sw(31, 0, 30)
        if flush: h.raw(sfence_vma_all)
        h.csrrw(7, CSR["mepc"], 0).addi(7, 7, 4).csrrw(0, CSR["mepc"], 7).raw(mret)
    prog = Asm().li(2, 0x401000).lw(10, 0, 2).raw(ecall).lw(11, 0, 2).raw(ecall)
    return {0: boot(satp_val(ROOT), 0x400000), 0x1000: handler(fix), 0x50000: prog,
            0x60000: [111], 0x68000: [222], **pt.parts()}
ok &= check("m5 改了页表项但没有 sfence.vma：读到旧值", run("m5", remap(False)), x10=111, x11=111)
ok &= check("m5 改了页表项并执行 sfence.vma：读到新值", run("m5", remap(True)), x10=111, x11=222)

# ---- m6：4 MiB 大页 ----
# 程序依次读 32 个相隔 4 KiB 的页，每页一个字。数据区在虚拟地址 0x800000 起的 4 MiB 里，
# 分别用 4 KiB 页和一个大页映射，比较 TLB 缺失次数。物理地址 0x800000 是 4 MiB 的整数倍。
def sweep6(super_page, pa=0x800000):
    pt = PT(ROOT, ROOT + 4096)
    pt.map(0x400000, 0x50000, V | R | X | U | A_ | D_)
    flags = V | R | W | U | A_ | D_
    if super_page: pt.super(0x800000, pa, flags)
    else:
        for i in range(32): pt.map(0x800000 + i * 4096, pa + i * 4096, flags)
    img = {0: boot(satp_val(ROOT), 0x400000), 0x1000: handler(), 0x50000: sweep_prog(32, 1, 1),
           0xa05008: [2424], **pt.parts()}
    return img
g4k = run("m6", sweep6(False)); gsp = run("m6", sweep6(True))
ok &= check("m6 4 KiB 页：32 个数据页每个至少缺失一次，每次缺失读两级页表", g4k, walks=2 * int(g4k["misses"]))
assert int(g4k["misses"]) >= 33
ok &= check("m6 大页：整个 4 MiB 只缺失一次，遍历只读一级页表", gsp, misses=2, walks=3)
# 大页内部的偏移有 22 位：虚拟地址 0xa05008 在大页内的偏移是 0x205008，对应物理地址 0xa05008
u6 = Asm().li(2, 0xa05008).lw(10, 0, 2).raw(ecall)
img = sweep6(True); img[0x50000] = u6
ok &= check("m6 大页内的地址翻译", run("m6", img), x10=2424)
img = sweep6(True, pa=0x900000)            # 物理地址没有按 4 MiB 对齐的大页是非法的
img[0x50000] = Asm().li(2, 0x800000).lw(10, 0, 2).raw(ecall)
ok &= check("m6 没有对齐的大页触发缺页", run("m6", img), x24=13, x25=0x800000)

print("大页对比：4 KiB 页缺失", g4k["misses"], "次，大页缺失", gsp["misses"], "次")

# 正文和幻灯片里的每一段 C 代码，必须逐字出现在某个代码文件中（单行示意除外）
srcs = [open(f).read() for f in glob.glob("*.c") + glob.glob("*.h")]
# 幻灯片上的代码可以去掉行尾注释，所以也和去掉行尾注释的版本比较
srcs += [re.sub(r"(\S)[ \t]+//.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md): continue
    for blk in re.findall(r"```c\n(.*?)\n```", open(md).read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
