from compose import and_, xor_

def carry(c, gs, ps, cin):
    """一组位的进位输出。gs、ps 是各位的生成信号和传播
    信号，最低位在前。第 j 位生成进位、其上各位全部传播，
    进位就会送出去，对每个 j 取或；cin 不为 None 时，
    再或上 cin 穿过全部各位的那一项。每一项是一个
    与非门，再用一个与非门汇总，所以只有两级。"""
    k = len(gs)
    terms = [[gs[j]] + ps[j + 1:k] for j in range(k)]
    if cin is not None:
        terms.append(ps + [cin])
    return c.nand(*[c.nand(*t) for t in terms])

def carry_unit(c, gs, ps, cin):
    """先行进位单元，一次求出进入第 1、2……位直到最高位
    向外的全部进位。每个进位都由 carry 直接算出。"""
    return [carry(c, gs[:k], ps[:k], cin)
            for k in range(1, len(gs) + 1)]

def lookahead_carries(c, gs, ps, cin, width=4):
    """分组的先行进位。每 width 位为一组，先求出各组的
    生成信号和传播信号，再把各组当作“位”递归地求出
    进入每一组的进位，组内的进位由各组自己求出。
    返回 [cin, 进入第 1 位的进位, ……, 最高位向外的进位]。"""
    n = len(gs)
    if n <= width:
        return [cin] + carry_unit(c, gs, ps, cin)
    spans = [(lo, min(lo + width, n)) for lo in range(0, n, width)]
    gg = [carry(c, gs[lo:hi], ps[lo:hi], None) for lo, hi in spans]
    gp = [and_(c, *ps[lo:hi]) for lo, hi in spans]
    into = lookahead_carries(c, gg, gp, cin, width)
    carries = [cin]
    for g, (lo, hi) in enumerate(spans):
        inner = carry_unit(c, gs[lo:hi - 1], ps[lo:hi - 1], into[g])
        carries += inner + [into[g + 1]]
    return carries

def lookahead_adder(c, xs, ys, cin, width=4):
    """先行进位加法器，接口与 ripple_adder 相同。先算出
    每一位的生成信号 g 与传播信号 p，再一次求出全部进位，
    最后每一位的和是 p 与进位的异或。"""
    gs = [and_(c, x, y) for x, y in zip(xs, ys)]
    ps = [xor_(c, x, y) for x, y in zip(xs, ys)]
    carries = lookahead_carries(c, gs, ps, cin, width)
    return [xor_(c, p, k) for p, k in zip(ps, carries)], carries
