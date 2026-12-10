# 开关级模型。开关网络用嵌套的元组表示：
#   ("n", "A") 是栅极接信号 A 的 nMOS，A 为 1 时导通；
#   ("p", "A") 是栅极接信号 A 的 pMOS，A 为 0 时导通；
#   ("series", x, y) 把子网络 x 和 y 串联，("parallel", x, y) 把它们并联。

def conducts(net, v):
    """在输入取值 v 下，开关网络 net 的两端是否导通。
    v 是信号名到 0 或 1 的字典。"""
    kind, *rest = net
    if kind == "n": return v[rest[0]] == 1
    if kind == "p": return v[rest[0]] == 0
    parts = [conducts(x, v) for x in rest]
    return all(parts) if kind == "series" else any(parts)

def gate_output(pull_up, pull_down, v):
    """上拉网络接在电源与输出之间，下拉网络接在输出与地之间，
    二者恰有一个导通，输出就是确定的 0 或 1。"""
    up, down = conducts(pull_up, v), conducts(pull_down, v)
    assert up != down, "上拉与下拉网络必须一个导通、一个断开"
    return 1 if up else 0

INV_UP, INV_DOWN = ("p", "A"), ("n", "A")      # 反相器：一个 pMOS，一个 nMOS
