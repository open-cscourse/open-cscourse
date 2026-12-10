from compose import and_
from modules import mux2_bus, decoder
from register import register

def mux_tree(c, sel, words):
    """从 2 的 len(sel) 次方个字里选出一个：先用地址的最低位两两选择，再用次低位，依此类推。
    sel[0] 是地址的最高位，与译码器的约定相同。"""
    for s in reversed(sel):
        words = [mux2_bus(c, s, words[k], words[k + 1]) for k in range(0, len(words), 2)]
    return words[0]

def regfile(c, clk, we, rd, rs1, rs2, wdata, p="x"):
    """两个读口、一个写口的寄存器堆。地址线都是最高位在前。
    读口是组合逻辑，地址一变，数据随之而变；写口在时钟上升沿写入。
    x0 没有触发器，它的每一位直接接到恒为 0 的线上。"""
    zero = c.nand()                           # 没有输入的与非门恒为 0
    sel = decoder(c, rd)
    regs = [[zero] * len(wdata)]
    for i in range(1, 2 ** len(rd)):
        regs.append(register(c, clk, and_(c, sel[i], we), wdata, f"{p}{i}."))
    return mux_tree(c, rs1, regs), mux_tree(c, rs2, regs)
