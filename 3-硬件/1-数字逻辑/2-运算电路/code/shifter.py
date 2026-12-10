from compose import and_
from modules import mux2_bus

def shift_right_stage(c, xs, amount, s, fill):
    """一级移位。s 为 1 时把 xs 右移 amount 位，左边空出的
    位补 fill；s 为 0 时原样通过。每一位是一个二选一选择器。"""
    n = len(xs)
    moved = [xs[i + amount] if i + amount < n else fill
             for i in range(n)]
    return mux2_bus(c, s, xs, moved)

def barrel_shifter(c, xs, shamt, left, arith):
    """桶形移位器。xs 最低位在前，shamt 是 log2(n) 位的移位量。
    left 为 1 时左移，arith 为 1 时算术右移。移位量的第 k 位
    控制一级“移 2 的 k 次方位”，所以只需要 log2(n) 级。
    左移先把各位的顺序反过来，右移之后再反过来。"""
    fill = and_(c, arith, xs[-1])         # 逻辑移位补 0，算术右移补符号位
    x = mux2_bus(c, left, xs, xs[::-1])
    for k, s in enumerate(shamt):
        x = shift_right_stage(c, x, 1 << k, s, fill)
    return mux2_bus(c, left, x, x[::-1])
