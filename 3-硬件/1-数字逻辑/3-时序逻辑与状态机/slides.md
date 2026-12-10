# 时序逻辑与状态机

## 把反相器的输出接回输入，网表里就有了环

<!-- 大纲 记住一个比特 -->

::: {.并排 left=36%}
![](fig/loop.svg){width=100%}

```python
    def gate(self, kind, *ins, name=None):
        out = name or f"g{len(self.gates)}"
        assert out not in self.gates and out not in self.inputs, f"线 {out} 已经存在"
        self.gates[out] = (kind, list(ins))
        return out

    def nand(self, *ins, name=None): return self.gate("nand", *ins, name=name)
    def nor(self, *ins, name=None):  return self.gate("nor", *ins, name=name)
```

```python
    def tick(self):
        """过一个时间单位，返回是否还有线在变化。"""
        new = {}
        for w in self.dirty:
            kind, ins = self.net.gates[w]
            new[w] = GATES[kind](*[self.wires[x] for x in ins])
        self.dirty = set()
        for w, v in new.items():
            if self.wires[w] != v:
                self.wires[w] = v
                self.dirty |= self.readers.get(w, set())
        return bool(self.dirty)

    def settle(self, limit=200):
        """一直走到所有的线都不再变化，返回用了多少个时间单位。"""
        for n in range(limit):
            if not self.tick(): return n
        raise Oscillation("电路在 %d 个时间单位内没有稳定" % limit)
```
:::

门可以连到还不存在的线，网表里就能出现环。模拟器每一拍让所有的门同时更新，一直走到没有线再变化；如果始终不稳定，就说明电路在振荡。

## 两个交叉耦合的或非门能记住一个比特

::: {.并排 left=44%}
![](fig/srlatch.svg){width=100%}

```python
from sim import Net, Sim

def sr_latch(c, s, r, p=""):
    """两个交叉耦合的或非门。每个门的输出都接到另一个门的输入，
    于是电路里出现了环。返回两根输出线 q 和它的反相 nq。"""
    q, nq = f"{p}q", f"{p}nq"
    c.nor(r, nq, name=q)
    c.nor(s, q, name=nq)
    return q, nq
```

```python
c = Net("s", "r")
sr_latch(c, "s", "r")
sim = Sim(c)
for s, r in ((0, 1), (0, 0), (1, 0), (0, 0), (1, 1), (1, 0), (0, 0)):
    sim.set({"s": s, "r": r}); sim.settle()
    print(f"s={s} r={r}  q={sim.wires['q']} nq={sim.wires['nq']}")
```
:::

S 和 R 都是 0 时电路保持原来的状态，S 置位，R 复位。S 和 R 同时为 1 是非法输入，同时松开时两个门会一起振荡。

## D 锁存器只在使能为 1 时跟随数据

::: {.并排 left=44%}
![](fig/dlatch.svg){width=100%}

```python
from srlatch import sr_latch

def d_latch(c, d, e, p=""):
    """电平敏感的 D 锁存器。使能 e 为 1 时 q 跟随 d，为 0 时保持。
    在 SR 锁存器前面加两个反相器和两个或非门，让 s 是 e 与 d，r 是 e 与非 d，二者不会同时为 1。"""
    nd, ne = c.nor(d, d), c.nor(e, e)
    s = c.nor(nd, ne)
    r = c.nor(d, ne)
    return sr_latch(c, s, r, p)
```

```python
c = Net("d", "e")
d_latch(c, "d", "e")
sim = Sim(c)
for d, e in ((1, 1), (0, 1), (1, 0), (0, 0), (1, 1)):
    sim.set({"d": d, "e": e}); sim.settle()
    print(f"d={d} e={e}  q={sim.wires['q']}")
```
:::

加上两个反相器和两个或非门之后，S 和 R 不可能同时为 1。使能为 1 的整段时间里输出都跟着输入变，所以把输出绕回输入时它会一直振荡。

## 两个锁存器串联，得到只在上升沿采样的触发器

::: {.并排 left=46%}
![](fig/dff-ms.svg){width=100%}
![](fig/dff-wave.svg){width=100%}

```python
from dlatch import d_latch

def dff(c, d, clk, p=""):
    """上升沿触发的 D 触发器，由两个 D 锁存器串联而成。
    时钟为 0 时主锁存器透明、从锁存器保持；时钟为 1 时主锁存器保持、从锁存器透明。
    输出线固定叫 p + "q"，所以环路里的门可以在触发器建好之前就引用它。"""
    start = len(c.gates)
    nclk = c.nor(clk, clk)
    qm, _ = d_latch(c, d, nclk, p + "m.")
    q, _ = d_latch(c, qm, clk, p)
    c.flops.append((d, q, list(c.gates)[start:]))
    return q
```

```python
def cycle(sim, values, watch=(), clk="clk"):
    """走完一个时钟周期。输入在时钟为 0 时就位，然后时钟上升、再下降，
    每一次变化之后都等电路稳定。返回 watch 里的线在上升沿之前的取值。"""
    sim.set({**values, clk: 0}); sim.settle()
    before = [sim.wires[w] for w in watch]
    sim.set({clk: 1}); sim.settle()
    sim.set({clk: 0}); sim.settle()
    return before
```
:::

时钟为 0 时主锁存器透明，时钟为 1 时从锁存器透明，数据没有办法一路穿过。输出只在上升沿更新，延迟 4 个时间单位。

## 带使能的寄存器在触发器前加一个选择器

<!-- 大纲 寄存器与存储阵列 -->

::: {.并排 left=40%}
![](fig/register.svg){width=100%}

```python
from dff import dff
from modules import mux2

def qnames(p, n):
    """n 位寄存器各位输出线的名字。最低位是第 0 位。"""
    return [f"{p}{i}.q" for i in range(n)]

def register(c, clk, en, ds, p="r"):
    """带使能的寄存器：每一位一个触发器，前面加一个二选一选择器。
    en 为 0 时选择器把触发器自己的输出送回输入，上升沿之后值不变；
    en 为 1 时送入新数据 ds。返回各位的输出线。"""
    qs = qnames(p, len(ds))
    for i, d in enumerate(ds):
        dff(c, mux2(c, en, qs[i], d), clk, f"{p}{i}.")
    return qs
```
:::

使能为 0 时选择器把输出送回输入，值保持不变；使能为 1 时装入新数据。

## 计数器由寄存器和加一电路组成

::: {.并排 left=48%}
![](fig/counter.svg){width=100%}

```python
from compose import not_, and_, xor_
from register import qnames
from dff import dff

def incrementer(c, bits):
    """加 1。从最低位起，某一位翻转，当且仅当比它低的各位全是 1。
    bits[0] 是最低位，返回和的各位，进位丢掉。"""
    out, carry = [], None
    for i, b in enumerate(bits):
        out.append(not_(c, b) if carry is None else xor_(c, b, carry))
        if i < len(bits) - 1:
            carry = b if carry is None else and_(c, carry, b)
    return out

def counter(c, clk, reset, n, p="cnt"):
    """n 位计数器：每个时钟上升沿加 1，reset 为 1 时清零。返回各位的输出线。"""
    qs = qnames(p, n)
    keep = not_(c, reset)
    for i, d in enumerate(incrementer(c, qs)):
        dff(c, and_(c, d, keep), clk, f"{p}{i}.")
    return qs
```
:::

每个周期寄存器换成加 1 之后的值，这就是 3.2.1 第 0 步里 PC 加 4 的硬件。进位一级一级向上传，位数越多路径越长。

## 寄存器堆有两个读口和一个写口

::: {.并排 left=50%}
![](fig/regfile.svg){width=100%}

```python
from compose import and_
from modules import mux2_bus, decoder
from register import register

def mux_tree(c, sel, words):
    """从 2 的 len(sel) 次方个字里选出一个：先用地址的最低位两两选择，再用次低位，依此类推。
    sel[0] 是地址的最高位，与译码器的约定相同。"""
    for s in reversed(sel):
        words = [mux2_bus(c, s, words[k], words[k + 1]) for k in range(0, len(words), 2)]
    return words[0]

def regfile(c, clk, we, rd, rs1, rs2, wdata, p="x"):
    """两个读口、一个写口的寄存器堆。地址线都是最高位在前。
    读口是组合逻辑，地址一变，数据随之而变；写口在时钟上升沿写入。
    x0 没有触发器，它的每一位直接接到恒为 0 的线上。"""
    zero = c.nand()
    sel = decoder(c, rd)
    regs = [[zero] * len(wdata)]
    for i in range(1, 2 ** len(rd)):
        regs.append(register(c, clk, and_(c, sel[i], we), wdata, f"{p}{i}."))
    return mux_tree(c, rs1, regs), mux_tree(c, rs2, regs)
```
:::

写译码器选中一个寄存器，读选择器从 32 个寄存器里选出一个。x0 没有触发器，直接接到恒为 0 的线上，测试与 3.2.1 的 C 寄存器堆逐周期一致。

## SRAM 用 6 个晶体管存一个比特

![](fig/sram-cell.svg){width=40%} ![](fig/sram-array.svg){width=34%}

两个反相器首尾相接存一位，字线打开存取晶体管，把单元接到位线上。同一行共用字线，同一列共用位线，读出放大器取出位线上的值。

## 串口接收器是一台三个状态的状态机

<!-- 大纲 状态机 -->

::: 上下
![](fig/fsm-diagram.svg){width=56%}

```python
    shift = int(phase == DATA)
    done = int(phase == STOP and rx == 1)
    if phase == DATA:
        nphase, ncount = (STOP, 0) if count == 7 else (DATA, count + 1)
    elif phase == IDLE and rx == 0:
        nphase, ncount = DATA, 0
    else:
        nphase, ncount = IDLE, 0
    return nphase, ncount, shift, done
```
:::

状态由阶段和已收到的数据位数组成。状态转移函数把当前状态和输入映射到下一个状态和输出，它是系统的规格，可以单独测试。

## 状态寄存器加上由真值表生成的组合逻辑

::: {.并排 left=36%}
![](fig/fsm-hw.svg){width=100%}

```python
def receiver(c, clk, rx):
    """在网表 c 中搭出接收器，返回 (移位寄存器各位, done 线)。"""
    state = qnames("st", 5)
    table = {out: [0] * 64 for out in ("p1", "p0", "c2", "c1", "c0", "shift", "done")}
    for i, (p1, p0, c2, c1, c0, r) in enumerate(product((0, 1), repeat=6)):
        phase, count = 2 * p1 + p0, 4 * c2 + 2 * c1 + c0
        nphase, ncount, shift, done = next_state(phase, count, r)
        # 七个输出依次是下一状态的五位、shift 和 done
        values = (nphase >> 1, nphase & 1, ncount >> 2,
                  (ncount >> 1) & 1, ncount & 1, shift, done)
        for out, v in zip(table, values):
            table[out][i] = v
    names = ("p1", "p0", "c2", "c1", "c0", "rx")
    logic = {}
    for out, t in table.items():
        logic[out] = embed(c, from_table_simplified(names, t), state + [rx])[0]
    for i, out in enumerate(("p1", "p0", "c2", "c1", "c0")):
        dff(c, logic[out], clk, f"st{i}.")
    # 移位寄存器：每一位在 shift 为 1 时换成高一位的值，最高位换成 rx
    sh = qnames("sh", 8)
    register(c, clk, logic["shift"], sh[1:] + [rx], "sh")
    return sh, logic["done"]
```
:::

穷举 64 种状态和输入，对每个输出生成真值表，交给组合逻辑一节的化简器得到电路，再接上 5 个触发器和一个移位寄存器。门级电路与状态转移函数逐周期相同。

## 数据必须在上升沿前后的窗口里保持稳定

<!-- 大纲 时序 -->

::: {.并排 left=40%}
![](fig/setup.svg){width=82%}

```python
from dff import dff, cycle
from sim import Net, Sim, Oscillation

def sample(old, t):
    """触发器里原来存着 old，数据 d 在时刻 t 变成相反的值，时钟的上升沿在时刻 0。
    返回上升沿之后触发器里的结果："new" 表示取到了新值，"old" 表示仍是旧值，
    "osc" 表示两个锁存器里的环一直振荡下去。"""
    c = Net("d", "clk")
    q = dff(c, "d", "clk")
    sim = Sim(c)
    cycle(sim, {"d": old})
    for time in range(min(t, 0), max(t, 0) + 1):
        if time == t:  sim.set({"d": 1 - old})
        if time == 0:  sim.set({"clk": 1})
        sim.tick()
    try: sim.settle()
    except Oscillation: return "osc"
    return "new" if sim.wires[q] == 1 - old else "old"
```
:::

在这个模拟器里，D 至少要在上升沿之前 1 个时间单位到达，并保持到之后 2 个时间单位，落在窗口里的变化会让触发器的环振荡。

## 最长的组合路径决定时钟周期

::: {.并排 left=44%}
![](fig/sta.svg){width=100%}

```python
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
```
:::

静态时序分析求出每个节点的最晚到达时间。3.2.1 的单周期处理器里，lw 的路径共 800 ps，加上寄存器的开销是 925 ps，最高频率约 1081 MHz。

## 跨时钟域的信号要经过两级同步器

![](fig/sync.svg){width=72%}

第一级触发器可能进入亚稳态，但它有一个周期的时间落到 0 或 1，第二级采样时输入几乎一定已经稳定。多位数据不能逐位同步，要用握手或格雷码编码的异步 FIFO。
