from inverter import conducts, gate_output

def dual(net):
    """对偶网络：串联与并联互换，nMOS 与 pMOS 互换。"""
    kind, *rest = net
    if kind == "n": return ("p", *rest)
    if kind == "p": return ("n", *rest)
    swapped = "parallel" if kind == "series" else "series"
    return (swapped, *[dual(x) for x in rest])

def transistors(net):
    """网络中的晶体管数，也就是 n 和 p 开关的个数。"""
    kind, *rest = net
    if kind in ("n", "p"): return 1
    return sum(transistors(x) for x in rest)

def cmos_gate(pull_down, v):
    """只需给出下拉网络，上拉网络取它的对偶。"""
    return gate_output(dual(pull_down), pull_down, v)

NAND = ("series", ("n", "A"), ("n", "B"))      # 两个 nMOS 串联：A、B 都为 1 时输出为 0
NOR  = ("parallel", ("n", "A"), ("n", "B"))    # 两个 nMOS 并联：A、B 有一个为 1 时输出为 0
