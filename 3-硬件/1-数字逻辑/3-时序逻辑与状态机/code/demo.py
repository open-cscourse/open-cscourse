"""正文里用到的小例子：python3 demo.py"""
from sim import Net, Sim
from srlatch import sr_latch
from dlatch import d_latch
from dff import dff, cycle
from register import register
from counter import counter
from regfile import regfile
from uart import run, frame
from window import sample
from sta import counts_correctly, flop_timing, netlist_period, min_period, mhz, DELAY, PREDS

# 一个反相器的输出接回自己的输入：输出每个时间单位翻转一次
c = Net()
c.nor("x", "x", name="x")
print("反馈的反相器", Sim(c).watch(["x"], 6)["x"])

# SR 锁存器：依次给出 (s, r)，观察 q 和 q 的反相
c = Net("s", "r")
sr_latch(c, "s", "r")
sim = Sim(c)
for s, r in ((0, 1), (0, 0), (1, 0), (0, 0), (1, 1), (1, 0), (0, 0)):
    sim.set({"s": s, "r": r}); sim.settle()
    print(f"s={s} r={r}  q={sim.wires['q']} nq={sim.wires['nq']}")

# 两个输入同时从 1 变回 0：两个门都想把输出翻到 1
sim.set({"s": 1, "r": 1}); sim.settle()
sim.set({"s": 0, "r": 0})
print("同时松开", sim.watch(["q", "nq"], 4))

# D 锁存器：e 为 1 时 q 跟随 d，为 0 时保持
c = Net("d", "e")
d_latch(c, "d", "e")
sim = Sim(c)
for d, e in ((1, 1), (0, 1), (1, 0), (0, 0), (1, 1)):
    sim.set({"d": d, "e": e}); sim.settle()
    print(f"d={d} e={e}  q={sim.wires['q']}")

# 如果把 D 锁存器的输出取反接回它自己的输入，使能期间它不停地翻转
c = Net("e")
d_latch(c, c.nor("q", "q"), "e")
sim = Sim(c)
sim.set({"e": 1})
print("透明时的反馈环", sim.watch(["q"], 24)["q"])

# 触发器：上升沿采样
c = Net("d", "clk")
dff(c, "d", "clk")
sim = Sim(c)
for d in (1, 0, 1, 1, 0):
    cycle(sim, {"d": d})
    print(f"一个周期之后 d={d} q={sim.wires['q']}")

# 触发器可以把自己的输出取反接回输入：每个周期恰好翻转一次
c = Net("clk")
dff(c, c.nor("q", "q"), "clk")
sim = Sim(c)
flips = []
for _ in range(6):
    cycle(sim, {})
    flips.append(sim.wires["q"])
print("触发器的反馈环", flips)

# 计数器：4 位，先清零
c = Net("clk", "reset")
qs = counter(c, "clk", "reset", 4)
sim = Sim(c)
cycle(sim, {"reset": 1})
values = []
for _ in range(18):
    cycle(sim, {"reset": 0})
    values.append(sum(sim.wires[q] << i for i, q in enumerate(qs)))
print("计数器", values)

# 触发器的建立时间和保持时间：数据在上升沿前后 t 个时间单位变化
print("数据变化的时刻 t 与结果", [(t, sample(0, t)) for t in range(-2, 4)])
print("触发器的 clk 到 q 和建立时间", flop_timing())

# 静态时序分析：4 位和 8 位计数器
for n in (4, 8, 16, 32):
    c = Net("clk", "reset")
    counter(c, "clk", "reset", n)
    period, path = netlist_period(c)
    print(f"{n} 位计数器最短周期 {period} ps，最高频率 {mhz(period):.0f} MHz")

# 用模拟验证：时钟周期的下限
for n in (4, 8):
    c = Net("clk", "reset")
    counter(c, "clk", "reset", n)
    predicted = netlist_period(c)[0] // 25
    works = [p for p in range(6, 40) if counts_correctly(n, p)]
    print(f"{n} 位计数器：分析预测至少 {predicted} 个时间单位，模拟中最短的可用周期是 {works[0]}")

# 3.2.1 的单周期处理器
print("单周期处理器", min_period(DELAY, PREDS, ["写回"], 0))
d = dict(DELAY, PC=100)
period, path = min_period(d, PREDS, ["写回"], 25)
print("加上寄存器的开销", period, "ps", f"{mhz(period):.0f} MHz")

# 串口接收器收到 0xA5 和 0x3C 两帧
print("串口接收器", [hex(b) for b in run([1, 1] + frame(0xA5) + [1] + frame(0x3C) + [1])])
