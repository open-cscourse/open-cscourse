from srlatch import sr_latch

def d_latch(c, d, e, p=""):
    """电平敏感的 D 锁存器。使能 e 为 1 时 q 跟随 d，为 0 时保持。
    在 SR 锁存器前面加两个反相器和两个或非门，让 s 是 e 与 d，r 是 e 与非 d，二者不会同时为 1。"""
    nd, ne = c.nor(d, d), c.nor(e, e)        # d 和 e 的反相
    s = c.nor(nd, ne)                        # e 且 d
    r = c.nor(d, ne)                         # e 且非 d
    return sr_latch(c, s, r, p)
