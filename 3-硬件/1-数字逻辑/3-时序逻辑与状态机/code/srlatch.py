from sim import Net, Sim

def sr_latch(c, s, r, p=""):
    """两个交叉耦合的或非门。每个门的输出都接到另一个门的输入，
    于是电路里出现了环。返回两根输出线 q 和它的反相 nq。"""
    q, nq = f"{p}q", f"{p}nq"
    c.nor(r, nq, name=q)
    c.nor(s, q, name=nq)
    return q, nq
