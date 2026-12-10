from sim import Net, Sim
from dff import dff, cycle
from window import sample
from counter import counter

UNIT_PS = 25      # 假设模拟器里的一个时间单位对应 25 ps

def arrival(delay, preds):
    """静态时序分析的核心：在有向无环图上，信号最晚什么时候到达每个节点。
    delay[n] 是节点 n 自己的延迟，preds[n] 是信号从哪些节点流入 n。
    节点的最晚到达时间等于它最慢的前驱的到达时间加上它自己的延迟。
    同时记下最慢的前驱，用来还原最长路径。"""
    at, slowest = {}, {}
    def visit(n):
        if n not in at:
            for p in preds[n]: visit(p)
            slowest[n] = max(preds[n], key=lambda p: at[p], default=None)
            at[n] = delay[n] + (at[slowest[n]] if preds[n] else 0)
    for n in delay: visit(n)
    return at, slowest

def min_period(delay, preds, sinks, setup):
    """时钟周期的下限：最晚到达某个寄存器输入端的时间，再加上寄存器的建立时间。
    返回周期和这条最长路径上的节点。"""
    at, slowest = arrival(delay, preds)
    worst = max(sinks, key=lambda s: at[s])
    path, n = [], worst
    while n is not None:
        path.append(n); n = slowest[n]
    return at[worst] + setup, path[::-1]

def flop_timing():
    """用模拟器测出触发器自己的两个参数，单位是时间单位：
    上升沿之后多久 q 才变化，以及数据至少要在上升沿之前多久到达。"""
    c = Net("d", "clk")
    q = dff(c, "d", "clk")
    sim = Sim(c)
    cycle(sim, {"d": 0})
    sim.set({"d": 1}); sim.settle(); sim.set({"clk": 1})
    clk_to_q = 0
    while sim.wires[q] == 0:
        sim.tick(); clk_to_q += 1
    setup = next(k for k in range(10) if all(sample(old, -k) == "new" for old in (0, 1)))
    return clk_to_q, setup

def netlist_period(c, unit_ps=UNIT_PS):
    """对一个同步电路的网表做静态时序分析：每个门延迟一个时间单位，
    触发器内部的门不参与，触发器的输出线是路径的起点，输入线也是起点，
    触发器的数据输入线是路径的终点。返回周期（ps）和最长路径。"""
    clk_to_q, setup = flop_timing()
    inside = {g for _, _, gates in c.flops for g in gates}
    delay = {w: 0 for w in c.inputs}
    preds = {w: [] for w in c.inputs}
    for w, (kind, ins) in c.gates.items():
        if w not in inside:
            delay[w], preds[w] = unit_ps, list(ins)
    for _, q, _ in c.flops:
        delay[q], preds[q] = clk_to_q * unit_ps, []
    return min_period(delay, preds, [d for d, _, _ in c.flops], setup * unit_ps)

def counts_correctly(n, period):
    """用周期固定为 period 个时间单位的时钟驱动 n 位计数器，时钟一半时间为 1，一半时间为 0。
    数完一整圈多一点，检查每个周期之后的计数是否都对。"""
    c = Net("clk", "reset")
    qs = counter(c, "clk", "reset", n)
    sim = Sim(c)
    cycle(sim, {"reset": 1})
    sim.set({"reset": 0})
    sim.settle()
    for k in range(1, 2 ** n + 5):
        sim.set({"clk": 1})
        for _ in range(period // 2): sim.tick()
        sim.set({"clk": 0})
        for _ in range(period - period // 2): sim.tick()
        if sum(sim.wires[q] << i for i, q in enumerate(qs)) != k % 2 ** n:
            return False
    return True

def mhz(period_ps):
    return 1e6 / period_ps

# 3.2.1 里的单周期处理器：每个功能部件的延迟（ps）和信号的流向。
# PC 是寄存器的输出，寄存器自己的开销在这里先取 0。
DELAY = {"PC": 0, "取指": 200, "读寄存器": 100, "ALU": 200, "访存": 200, "写回": 100}
PREDS = {"PC": [], "取指": ["PC"], "读寄存器": ["取指"], "ALU": ["读寄存器"],
         "访存": ["ALU"], "写回": ["ALU", "访存"]}      # add 的结果直接写回，lw 要经过访存
