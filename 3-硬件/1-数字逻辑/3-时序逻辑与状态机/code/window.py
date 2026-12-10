from dff import dff, cycle
from sim import Net, Sim, Oscillation

def sample(old, t):
    """触发器里原来存着 old，数据 d 在时刻 t 变成相反的值，时钟的上升沿在时刻 0。
    返回上升沿之后触发器里的结果："new" 表示取到了新值，"old" 表示仍是旧值，
    "osc" 表示两个锁存器里的环一直振荡下去。"""
    c = Net("d", "clk")
    q = dff(c, "d", "clk")
    sim = Sim(c)
    cycle(sim, {"d": old})                       # 先把 old 存进去
    for time in range(min(t, 0), max(t, 0) + 1):
        if time == t:  sim.set({"d": 1 - old})
        if time == 0:  sim.set({"clk": 1})
        sim.tick()
    try: sim.settle()
    except Oscillation: return "osc"
    return "new" if sim.wires[q] == 1 - old else "old"
