from compose import not_, xor_

def mux2_bus(c, s, xs, ys):
    """二选一选择器：s 为 0 时输出 xs，为 1 时输出 ys。
    xs、ys 是等宽的线列表，共用一个选择信号。"""
    ns = not_(c, s)
    outs = []
    for x, y in zip(xs, ys):
        outs.append(c.nand(c.nand(x, ns), c.nand(y, s)))
    return outs

def mux2(c, s, a, b):
    return mux2_bus(c, s, [a], [b])[0]

def decoder(c, sel):
    """译码器：sel 的值为 i 时，只有第 i 根输出线为 1。
    sel[0] 是最高位。"""
    n = len(sel)
    inv = [not_(c, s) for s in sel]
    outs = []
    for i in range(2 ** n):
        bits = format(i, f"0{n}b")
        # 第 i 根输出线为 1，当且仅当每一位都与 i 相符，
        # 也就是每个“不符”的信号都是 0
        wrong = [s if b == "0" else ns for s, ns, b in zip(sel, inv, bits)]
        outs.append(c.nor(*wrong))
    return outs

def equal(c, xs, ys):
    """相等比较器：对应位全部相同时输出 1。"""
    return c.nor(*[xor_(c, x, y) for x, y in zip(xs, ys)])
