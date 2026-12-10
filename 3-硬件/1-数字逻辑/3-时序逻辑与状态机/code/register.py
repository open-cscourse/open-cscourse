from dff import dff
from modules import mux2

def qnames(p, n):
    """n 位寄存器各位输出线的名字。最低位是第 0 位。"""
    return [f"{p}{i}.q" for i in range(n)]

def register(c, clk, en, ds, p="r"):
    """带使能的寄存器：每一位一个触发器，前面加一个二选一选择器。
    en 为 0 时选择器把触发器自己的输出送回输入，上升沿之后值不变；
    en 为 1 时送入新数据 ds。返回各位的输出线。"""
    qs = qnames(p, len(ds))
    for i, d in enumerate(ds):
        dff(c, mux2(c, en, qs[i], d), clk, f"{p}{i}.")
    return qs
