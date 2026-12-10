from gates import GATES

def levels(c):
    """每根线的逻辑级数：输入线为 0，
    门的输出线比它最深的输入线多 1。"""
    lv = {w: 0 for w in c.inputs}
    for out, (kind, ins) in c.gates.items():
        lv[out] = 1 + max((lv[w] for w in ins), default=0)
    return lv

def depth(c):
    """最长路径上的门数。"""
    lv = levels(c)
    return max(lv[w] for w in c.outputs)

def critical_path(c):
    """返回最长路径上的线，从输入线一直到输出线。"""
    lv = levels(c)
    w = max(c.outputs, key=lv.get)
    path = [w]
    while w in c.gates and c.gates[w][1]:
        w = max(c.gates[w][1], key=lv.get)
        path.append(w)
    return path[::-1]

def trace(c, old, new, wire, ticks):
    """每个门的延迟都是一个单位。输入在时刻 0 从 old 突变为 new，
    返回线 wire 在时刻 0 到 ticks 的取值。"""
    cur = c.evaluate(old)
    cur.update(new)                       # 输入突变了，门还没来得及反应
    history = [cur[wire]]
    for _ in range(ticks):
        prev, cur = cur, dict(new)
        for out, (kind, ins) in c.gates.items():
            cur[out] = GATES[kind](*[prev[w] for w in ins])
        history.append(cur[wire])
    return history
