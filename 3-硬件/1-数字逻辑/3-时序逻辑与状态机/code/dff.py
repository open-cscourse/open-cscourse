from dlatch import d_latch

def dff(c, d, clk, p=""):
    """上升沿触发的 D 触发器，由两个 D 锁存器串联而成。
    时钟为 0 时主锁存器透明、从锁存器保持；时钟为 1 时主锁存器保持、从锁存器透明。
    输出线固定叫 p + "q"，所以环路里的门可以在触发器建好之前就引用它。"""
    start = len(c.gates)
    nclk = c.nor(clk, clk)
    qm, _ = d_latch(c, d, nclk, p + "m.")    # 主锁存器
    q, _ = d_latch(c, qm, clk, p)            # 从锁存器
    c.flops.append((d, q, list(c.gates)[start:]))
    return q

def cycle(sim, values, watch=(), clk="clk"):
    """走完一个时钟周期。输入在时钟为 0 时就位，然后时钟上升、再下降，
    每一次变化之后都等电路稳定。返回 watch 里的线在上升沿之前的取值。"""
    sim.set({**values, clk: 0}); sim.settle()
    before = [sim.wires[w] for w in watch]
    sim.set({clk: 1}); sim.settle()
    sim.set({clk: 0}); sim.settle()
    return before
