import json, sys
from dff import dff
from sim import Net, Sim

# 边沿触发的演示：d 在时钟为 0 时变成 1，上升沿之后 q 变成 1；
# d 在时钟为 1 时变回 0，q 不受影响；时钟下降之后主锁存器跟上 d；下一个上升沿 q 才变回 0。
EVENTS = {2: {"d": 1}, 12: {"clk": 1}, 18: {"d": 0}, 26: {"clk": 0}, 36: {"clk": 1}, 46: {"clk": 0}}
NAMES = ["d", "clk", "m.q", "q"]       # 数据、时钟、主锁存器的输出、触发器的输出

def waveform(end=52):
    """按单位延迟模拟，返回各条线在时刻 0 到 end 的取值。"""
    c = Net("d", "clk")
    dff(c, "d", "clk")
    sim = Sim(c)
    sim.settle()
    history = {w: [] for w in NAMES}
    for t in range(end + 1):
        sim.set(EVENTS.get(t, {}))
        for w in NAMES: history[w].append(sim.wires[w])
        sim.tick()
    return history

if __name__ == "__main__":
    json.dump(waveform(), open(sys.argv[1], "w"))
