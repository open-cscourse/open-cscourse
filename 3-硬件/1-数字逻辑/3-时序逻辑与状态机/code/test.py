"""测试本小节的全部代码：python3 test.py"""
import os, re, glob, sys, json, random, subprocess
from itertools import product
os.chdir(os.path.dirname(os.path.abspath(__file__)))
from gates import Circuit
from modules import mux2
from timing import trace
from sim import Net, Sim, Oscillation
from srlatch import sr_latch
from dlatch import d_latch
from dff import dff, cycle
from window import sample
from register import register, qnames
from counter import counter, incrementer
from regfile import regfile
from uart import IDLE, DATA, STOP, next_state, run, frame, receiver
from sta import arrival, min_period, flop_timing, netlist_period, counts_correctly, mhz, DELAY, PREDS
import wave

ok = True
def test(name, cond):
    global ok
    print("PASS" if cond else "FAIL", name)
    ok &= bool(cond)

def oscillates(sim):
    try: sim.settle(); return False
    except Oscillation: return True

def word(sim, names):
    return sum(sim.wires[w] << i for i, w in enumerate(names))     # names[0] 是最低位

random.seed(2024)

# 模拟器：反馈、振荡、自洽的初始状态，以及与 3.1.1 的 trace 一致
c = Net(); c.nor("x", "x", name="x")
sim = Sim(c)
test("反相器接回自己的输入后输出每一拍翻转", sim.watch(["x"], 5)["x"] == [1, 0, 1, 0, 1, 0] and oscillates(sim))
c = Net("s", "r"); sr_latch(c, "s", "r")
sim = Sim(c)
test("通电后的初始状态是自洽的", sim.tick() is False and sim.wires["q"] != sim.wires["nq"])
c = Net("s", "a", "b"); y = mux2(c, "s", "a", "b"); c.outputs.append(y)
sim = Sim(c); sim.set({"s": 1, "a": 1, "b": 1}); sim.settle(); sim.set({"s": 0})
test("没有环的电路里模拟器与 3.1.1 的 trace 给出同样的毛刺",
     sim.watch([y], 4)[y] == trace(c, dict(s=1, a=1, b=1), dict(s=0, a=1, b=1), y, 4) == [1, 1, 0, 1, 1])
good = True
for bits in product((0, 1), repeat=3):
    sim = Sim(c); sim.set(dict(zip(c.inputs, bits))); sim.settle()
    good &= sim.wires == c.evaluate(dict(zip(c.inputs, bits)))
test("稳定之后模拟器的取值与 Circuit.evaluate 一致", good)

# SR 锁存器
c = Net("s", "r"); sr_latch(c, "s", "r")
sim = Sim(c)
def drive(s, r):
    sim.set({"s": s, "r": r}); sim.settle()
    return sim.wires["q"], sim.wires["nq"]
test("置位、保持、复位、保持", [drive(*sr) for sr in ((1, 0), (0, 0), (0, 1), (0, 0))] == [(1, 0), (1, 0), (0, 1), (0, 1)])
good, state = True, 0
for _ in range(300):
    s, r = random.choice(((0, 0), (1, 0), (0, 1)))
    state = 1 if (s, r) == (1, 0) else 0 if (s, r) == (0, 1) else state
    good &= drive(s, r) == (state, 1 - state)
test("随机的置位和复位序列：q 总是最后一次的结果", good)
test("S 和 R 同时为 1 时两个输出都是 0", drive(1, 1) == (0, 0))
sim.set({"s": 0, "r": 0})
test("S 和 R 同时松开时两个输出一起振荡", sim.watch(["q", "nq"], 4) == {"q": [0, 1, 0, 1, 0], "nq": [0, 1, 0, 1, 0]} and oscillates(sim))
drive(1, 1); drive(1, 0)
test("先松开一个就能得到确定的结果", drive(0, 0) == (1, 0))

# D 锁存器
c = Net("d", "e"); d_latch(c, "d", "e")
sim = Sim(c)
good, state = True, 0
for _ in range(400):
    d, e = random.randint(0, 1), random.randint(0, 1)
    sim.set({"e": 0}); sim.settle()           # d 和 e 不同时变化，否则就是 d 的保持时间不够
    sim.set({"d": d}); sim.settle()
    sim.set({"e": e}); sim.settle()
    state = d if e else state
    good &= (sim.wires["q"], sim.wires["nq"]) == (state, 1 - state)
test("D 锁存器：e 为 1 时跟随 d，为 0 时保持", good)
test("D 锁存器共 6 个门", len(c.gates) == 6)
c = Net("e"); d_latch(c, c.nor("q", "q"), "e")
sim = Sim(c); sim.set({"e": 1})
test("透明的锁存器接成反馈环会一直振荡", oscillates(sim))
sim = Sim(c); sim.set({"e": 0}); sim.settle()
test("使能为 0 时同一个反馈环是稳定的", not oscillates(sim))

# 边沿触发的 D 触发器
c = Net("d", "clk"); q = dff(c, "d", "clk")
test("触发器由 13 个门构成", len(c.gates) == 13)
sim = Sim(c)
good = True
for _ in range(100):
    d = random.randint(0, 1)
    cycle(sim, {"d": d}); good &= sim.wires[q] == d
test("一个周期之后 q 等于上升沿时的 d", good)
sim.set({"d": 1, "clk": 0}); sim.settle(); sim.set({"clk": 1}); sim.settle()
sim.set({"d": 0}); sim.settle()
test("时钟为 1 的时候 d 变化，q 不变", sim.wires[q] == 1)
sim.set({"clk": 0}); sim.settle()
test("时钟下降的时候 q 也不变", sim.wires[q] == 1)
sim.set({"d": 1}); sim.settle()
test("时钟为 0 的时候 d 变化，q 不变", sim.wires[q] == 1 and sim.wires["m.q"] == 1)
sim.set({"d": 0}); sim.settle()
test("时钟为 0 的时候主锁存器跟随 d，从锁存器保持", sim.wires["m.q"] == 0 and sim.wires[q] == 1)
c = Net("clk"); dff(c, c.nor("q", "q"), "clk")
sim = Sim(c)
flips = []
for _ in range(6):
    cycle(sim, {}); flips.append(sim.wires["q"])
test("触发器的输出取反接回输入：每个周期翻转一次", flips == [1, 0, 1, 0, 1, 0] or flips == [0, 1, 0, 1, 0, 1])
wf = json.load(open("../fig/wave.json"))
test("fig/wave.json 与模拟结果一致", wf == wave.waveform())
test("q 在上升沿之后 4 个时间单位才变化", [i for i, (a, b) in enumerate(zip(wf["q"], wf["q"][1:])) if a != b][0] + 1 == 12 + 4)

# 建立时间与保持时间
test("数据在上升沿之前至少 1 个时间单位变化，一定取到新值", all(sample(old, t) == "new" for old in (0, 1) for t in range(-6, 0)))
test("数据在上升沿之后至少 2 个时间单位才变化，一定保持旧值", all(sample(old, t) == "old" for old in (0, 1) for t in range(2, 8)))
test("数据在窗口里变化时，触发器的环会振荡", all("osc" in (sample(old, 0), sample(old, 1)) for old in (0, 1)))
test("测出的 clk 到 q 是 4，建立时间是 1", flop_timing() == (4, 1))

# 带使能的寄存器
c = Net("clk", "en", *[f"d{i}" for i in range(5)])
qs = register(c, "clk", "en", [f"d{i}" for i in range(5)], "r")
sim = Sim(c)
good, state = True, word(sim, qs)
for _ in range(200):
    en, v = random.randint(0, 1), random.getrandbits(5)
    cycle(sim, {"en": en, **{f"d{i}": (v >> i) & 1 for i in range(5)}})
    state = v if en else state
    good &= word(sim, qs) == state
test("带使能的寄存器：使能为 1 时装入，为 0 时保持", good)
test("寄存器每一位 13 个门加 4 个门的选择器", len(c.gates) == 5 * 17)

# 计数器
c = Net("clk", "reset"); qs = counter(c, "clk", "reset", 4)
sim = Sim(c)
cycle(sim, {"reset": 1})
test("清零", word(sim, qs) == 0)
seen = []
for _ in range(20):
    cycle(sim, {"reset": 0}); seen.append(word(sim, qs))
test("4 位计数器依次数到 15，再回到 0", seen == [(k + 1) % 16 for k in range(20)])
cycle(sim, {"reset": 1})
test("数到一半时清零", word(sim, qs) == 0)
c = Net("a0", "a1", "a2", "a3"); outs = incrementer(c, c.inputs); c.outputs += outs
good = True
for v in range(16):
    sim = Sim(c); sim.set({f"a{i}": (v >> i) & 1 for i in range(4)}); sim.settle()
    good &= word(sim, outs) == (v + 1) % 16
test("加一电路穷举 16 个输入", good)
# 3.2.1 第 0 步：pc = pc + 4。低两位恒为 0，只需要数高位
c = Net("clk", "reset"); qs = counter(c, "clk", "reset", 6)
sim = Sim(c); cycle(sim, {"reset": 1})
pcs = []
for _ in range(5):
    pcs.append(4 * word(sim, qs)); cycle(sim, {"reset": 0})
test("计数器当程序计数器：pc 每个周期加 4", pcs == [0, 4, 8, 12, 16])

# 寄存器堆：与 3.2.1 的 C 模拟器里的寄存器堆比较
subprocess.run(["gcc", "-std=c11", "-Wall", "-Wextra", "-Werror", "-o", "regfile_ref", "regfile_ref.c"], check=True)
def bits(v, n): return [(v >> (n - 1 - i)) & 1 for i in range(n)]       # 最高位在前
c = Net("clk", "we", *[f"rd{i}" for i in range(5)], *[f"a{i}" for i in range(5)],
        *[f"b{i}" for i in range(5)], *[f"w{i}" for i in range(32)])
rd, ra, rb, wd = ([f"{p}{i}" for i in range(n)] for p, n in (("rd", 5), ("a", 5), ("b", 5), ("w", 32)))
A, B = regfile(c, "clk", "we", rd, ra, rb, wd)
sim = Sim(c)
def step(rs1, rs2, r, we, data):
    """走一个周期，返回上升沿之前两个读口的值。"""
    v = {"we": we}
    for names, value, n in ((rd, r, 5), (ra, rs1, 5), (rb, rs2, 5), (wd, data, 32)):
        v.update(zip(names, bits(value, n)))
    got = cycle(sim, v, A + B)
    return sum(b << (31 - i) for i, b in enumerate(got[:32])), sum(b << (31 - i) for i, b in enumerate(got[32:]))
ops = [(0, 0, i, 1, random.getrandbits(32)) for i in range(1, 32)]          # 先把 x1 到 x31 都写一遍
ops += [(0, 0, 0, 1, 0xdeadbeef), (0, 0, 0, 0, 0)]                           # 往 x0 写，再读
ops += [(random.randrange(32), random.randrange(32), random.randrange(32), random.randrange(2), random.getrandbits(32)) for _ in range(150)]
mine = [step(*o) for o in ops]
want = subprocess.run(["./regfile_ref"], input="".join("%d %d %d %d %x\n" % o for o in ops),
                      capture_output=True, text=True, check=True).stdout.split("\n")[:-1]
test("寄存器堆在 180 多个周期里的读出与 C 模拟器一致", [f"{a:x} {b:x}" for a, b in mine] == want)
test("往 x0 写入之后，x0 仍然读出 0", step(0, 0, 0, 1, 0xffffffff) == (0, 0) and step(0, 0, 0, 0, 0) == (0, 0))
step(0, 0, 7, 1, 0x1234)
test("写入和读出：同一个周期里读到的是旧值，下一个周期才是新值", step(7, 7, 7, 1, 0x5678) == (0x1234, 0x1234) and step(7, 0, 0, 0, 0) == (0x5678, 0))
test("两个读口可以同时读不同的寄存器", step(3, 7, 0, 0, 0)[1] == 0x5678)
test("寄存器堆约有 2.3 万个门", 22000 < len(c.gates) < 24000)

# 串口接收器
test("空闲时 rx 为 1，保持空闲", next_state(IDLE, 0, 1) == (IDLE, 0, 0, 0))
test("起始位使状态机进入收数据", next_state(IDLE, 0, 0) == (DATA, 0, 0, 0))
test("收数据时每个周期移入一位", next_state(DATA, 3, 1) == (DATA, 4, 1, 0) and next_state(DATA, 7, 0) == (STOP, 0, 1, 0))
test("停止位为 1 时输出 done，为 0 是帧错误", next_state(STOP, 0, 1) == (IDLE, 0, 0, 1) and next_state(STOP, 0, 0) == (IDLE, 0, 0, 0))
test("一帧有 10 位，最低位在先", frame(0xA5) == [0, 1, 0, 1, 0, 0, 1, 0, 1, 1])
test("接收两个字节", run([1, 1] + frame(0xA5) + frame(0x3C) + [1]) == [0xA5, 0x3C])
test("停止位错误的帧被丢弃", run(frame(0xFF)[:-1] + [0, 1, 1]) == [])
good = True
for b in range(256): good &= run([1] + frame(b) + [1]) == [b]
test("全部 256 个字节都能收到", good)
c = Net("clk", "rx"); sh, done = receiver(c, "clk", "rx")
test("硬件实现的门数", len(c.gates) < 300)
sim = Sim(c)
stream = [1, 1]
for b in (0xA5, 0x00, 0xFF, 0x3C, 0x81): stream += frame(b) + [1] * random.randint(0, 3)
got = []
for r in stream:
    d, *v = cycle(sim, {"rx": r}, [done] + sh)
    if d: got.append(sum(x << i for i, x in enumerate(v)))
test("门级接收器收到的字节与软件状态机一致", got == run(stream) == [0xA5, 0x00, 0xFF, 0x3C, 0x81])
noise = [random.randint(0, 1) for _ in range(600)]
sim = Sim(c); phase, count = IDLE, 0
good = True
for r in noise:
    d, *v = cycle(sim, {"rx": r}, [done, "st0.q", "st1.q", "st2.q", "st3.q", "st4.q"])
    nphase, ncount, shift, dn = next_state(phase, count, r)
    good &= d == dn and 2 * v[0] + v[1] == phase and 4 * v[2] + 2 * v[3] + v[4] == count
    phase, count = nphase, ncount
test("随机输入下，门级接收器的状态和输出与状态转移函数逐周期相同", good)

# 静态时序分析
delay = {"a": 1, "b": 2, "c": 3, "d": 1}
preds = {"a": [], "b": ["a"], "c": ["a"], "d": ["b", "c"]}
test("最晚到达时间取最慢的前驱", arrival(delay, preds)[0] == {"a": 1, "b": 3, "c": 4, "d": 5})
test("最长路径", min_period(delay, preds, ["d"], 2) == (7, ["a", "c", "d"]))
test("3.2.1 的单周期处理器：周期由 lw 的路径决定，是 800 ps",
     min_period(DELAY, PREDS, ["写回"], 0) == (800, ["PC", "取指", "读寄存器", "ALU", "访存", "写回"]))
test("最高频率 1250 MHz", mhz(800) == 1250)
test("加上寄存器的开销之后是 925 ps", min_period(dict(DELAY, PC=100), PREDS, ["写回"], 25)[0] == 925)
periods = {}
for n in (4, 8, 16):
    c = Net("clk", "reset"); counter(c, "clk", "reset", n)
    periods[n] = netlist_period(c)
test("计数器的最短周期随位数增加", [periods[n][0] for n in (4, 8, 16)] == [350, 550, 950])
c = Net("clk", "reset"); counter(c, "clk", "reset", 4)
test("最长路径从最低位触发器的输出出发，到某个触发器的输入结束",
     periods[4][1][0] == "cnt0.q" and periods[4][1][-1] in [d for d, _, _ in c.flops])
for n in (4, 8):
    p = periods[n][0] // 25
    test(f"{n} 位计数器：分析给出的周期可用，比它短 2 个单位的不可用", counts_correctly(n, p) and not counts_correctly(n, p - 2))

# 正文里 ```text 块给出的运行结果，必须是 demo.py 的真实输出
demo = subprocess.run([sys.executable, "demo.py"], capture_output=True, text=True, check=True).stdout.split("\n")
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md): continue
    for blk in re.findall(r"```text\n(.*?)\n```", open(md).read(), re.S):
        for line in blk.split("\n"):
            if line not in demo:
                ok = False
                print("FAIL", md, "里的运行结果不是 demo.py 的输出：", line)

# 正文和幻灯片里的每一段 Python 代码，必须逐字出现在某个代码文件中
srcs = [open(f).read() for f in glob.glob("*.py")]
# 幻灯片上的代码可以去掉行尾注释，所以也和去掉行尾注释的版本比较
srcs += [re.sub(r"(\S)[ \t]+#.*$", r"\1", s, flags=re.M) for s in srcs]
for md in ("../content.md", "../slides.md"):
    if not os.path.exists(md): continue
    for blk in re.findall(r"```python\n(.*?)\n```", open(md).read(), re.S):
        if "\n" in blk and not any(blk in s for s in srcs):
            ok = False
            print("FAIL", md, "里的代码与 code/ 不一致：", blk.split("\n")[0])
    for blk in re.findall(r"```c\n(.*?)\n```", open(md).read(), re.S):
        if "\n" in blk and blk not in open("regfile_ref.c").read():
            ok = False
            print("FAIL", md, "里的 C 代码与 code/ 不一致：", blk.split("\n")[0])
print("代码一致性检查完成")
sys.exit(0 if ok else 1)
