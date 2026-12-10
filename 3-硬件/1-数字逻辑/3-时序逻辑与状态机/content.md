# 时序逻辑与状态机

“门电路与组合逻辑”一节里的电路都没有记忆：输入一变，输出随之而变，什么也不会留下。可是 3.2.1 里的处理器每个周期都要记住程序计数器 PC 和 32 个寄存器的值，上一个周期算出的结果要留到下一个周期才用。本小节要回答的问题是，用那些没有记忆的门，怎样搭出能记住东西的电路。

答案只有一个办法，就是把门的输出接回它自己的输入，让电路里出现环。本小节沿着这条线索一步一步往上搭：先用两个或非门搭出能记住一个比特的锁存器，再加门控得到 D 锁存器，再用两个锁存器串联得到只在时钟上升沿采样的触发器；有了触发器，就可以搭寄存器、计数器和寄存器堆，也就是 3.2.1 里处理器的全部状态；最后说明怎样把一台状态机写成“状态寄存器加组合逻辑”，以及时钟周期为什么由最长的组合路径决定，这正好回答 3.2.1 里“一个周期要多长”的问题。

全部同步数字系统都由状态寄存器和组合逻辑两部分构成。组合逻辑读入当前的状态和输入，算出下一个状态和输出；时钟的每个上升沿，所有状态寄存器同时换成新的状态。3.2.1 的处理器是这样，本小节的串口接收器也是这样。

代码在 `code/` 目录下，建立在“门电路与组合逻辑”的门级模拟器之上：`gates.py`、`compose.py`、`modules.py`、`sop.py`、`simplify.py` 和 `timing.py` 是从那一小节原样复制来的，其余是本小节新写的。`python3 test.py` 运行全部测试，`python3 demo.py` 打印正文里用到的运行结果。

## 把输出接回输入

“门电路与组合逻辑”里的网表有一条规定：门只能连到已经存在的线，所以电路里没有环，网表的顺序就是求值的顺序。要搭有记忆的电路，必须打破这条规定。最简单的反馈是把一个反相器的输出接回自己的输入：

![一个反相器的输出接回自己的输入。蓝色的反馈线是这一步新加的。](fig/loop.svg){width=36%}

这个电路没有稳定的状态。输出是 1，反相器就要把输出变成 0；输出是 0，又要变回 1。门的输出不会在零时间内变化，所以它每经过一个门的延迟翻转一次，成为一个振荡器。要在模拟器里看到这个现象，需要两处改动。

第一，网表要允许有环。`Net` 继承了 `Circuit`，但它的 `gate` 方法不再检查输入线是否已经存在，并且允许用 `name` 事先给输出线取名，这样环里靠后的门才能被先写出的门引用。

第二，求值不能再沿网表的顺序一遍走完，因为有环的电路里没有“从输入到输出”的顺序。模拟器改用“门电路与组合逻辑”里 `trace` 函数的办法：每个门的延迟是一个时间单位，每一拍所有的门同时根据上一拍的值算出新值。这就是 `Sim` 的 `tick`。为了在大电路里也跑得动，`tick` 只重新计算输入刚刚变化过的门，这与全部重算的结果相同，因为输入没有变的门，输出也不会变。`settle` 一直走到没有任何线再变化为止；如果走了很久还不稳定，就说明电路在振荡。

```python
from gates import Circuit, GATES

class Net(Circuit):
    """允许有环的网表。门可以连到尚未定义的线，这样才能把输出接回输入。
    需要在环里引用的线，用 name 参数事先取好名字。"""
    def __init__(self, *inputs):
        super().__init__(*inputs)
        self.flops = []                   # 记录每个触发器：(输入线, 输出线, 它包含的门)

    def gate(self, kind, *ins, name=None):
        out = name or f"g{len(self.gates)}"
        assert out not in self.gates and out not in self.inputs, f"线 {out} 已经存在"
        self.gates[out] = (kind, list(ins))
        return out

    def nand(self, *ins, name=None): return self.gate("nand", *ins, name=name)
    def nor(self, *ins, name=None):  return self.gate("nor", *ins, name=name)
```

```python
class Oscillation(Exception):
    pass

class Sim:
    """按单位延迟逐拍模拟。每一拍，每个门都根据上一拍的值算出新值，
    只有输入刚变过的门才需要重新计算。"""
    def __init__(self, net):
        self.net = net
        self.wires = self.power_on()
        self.readers = {}                 # 每根线被哪些门读取
        for out, (kind, ins) in net.gates.items():
            for w in ins: self.readers.setdefault(w, set()).add(out)
        self.dirty = set(net.gates)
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

用它看一下刚才的反相器，把一个或非门的两个输入都接到自己的输出上就得到了它：

```python
c = Net()
c.nor("x", "x", name="x")
print("反馈的反相器", Sim(c).watch(["x"], 6)["x"])
```

```text
反馈的反相器 [1, 0, 1, 0, 1, 0, 1]
```

输出每个时间单位翻转一次，`settle` 对它会抛出 `Oscillation`。

还有一个细节。有环的电路刚通电时，环里的值是不确定的，实际芯片上哪个值都有可能。模拟器需要一个起点，`power_on` 求出一个自洽的初始状态：从每根线出发递归地求值，如果绕回了正在求值的那根线，就先把它当作 0。后面的测试都不依赖通电之后环里是 0 还是 1，需要确定的值时，总是先把值写进去。完整的 `Sim` 还有 `set`、`watch` 等几个小方法，见 `code/sim.py`。

## SR 锁存器

把两个或非门的输出交叉接到对方的输入上，就得到最小的记忆元件，叫作 SR 锁存器（SR latch）。它有两个输入，置位端 S（set）和复位端 R（reset），两个输出，Q 和它的反相。

![交叉耦合的或非门构成的 SR 锁存器，两个门都是这一步新加的。上面的门的输入是 R 和下面门的输出，下面的门的输入是 S 和上面门的输出。](fig/srlatch.svg){width=46%}

或非门在任一输入为 1 时输出 0，两个输入都是 0 时才输出 1。分四种情形来看。R 和 S 都是 0 时，每个门都相当于一个反相器，两个反相器首尾相接，有两个稳定的状态，一个是 Q 为 1 而它的反相为 0，另一个是 Q 为 0 而它的反相为 1。电路停在原来的那个状态上，这就是保持。S 为 1、R 为 0 时，下面的门输出 0，上面的门因此输入全 0，输出 1，Q 变成 1，之后即使 S 变回 0，两个门也在互相维持对方的输出，Q 仍然是 1，这是置位。R 为 1、S 为 0 时对称，Q 变成 0，是复位。代码只有两行，每个门的输出线用 `name` 事先取好名字，才能互相引用：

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

依次给出 (S, R)，观察两个输出：

```python
c = Net("s", "r")
sr_latch(c, "s", "r")
sim = Sim(c)
for s, r in ((0, 1), (0, 0), (1, 0), (0, 0), (1, 1), (1, 0), (0, 0)):
    sim.set({"s": s, "r": r}); sim.settle()
    print(f"s={s} r={r}  q={sim.wires['q']} nq={sim.wires['nq']}")
```

```text
s=0 r=1  q=0 nq=1
s=0 r=0  q=0 nq=1
s=1 r=0  q=1 nq=0
s=0 r=0  q=1 nq=0
s=1 r=1  q=0 nq=0
s=1 r=0  q=1 nq=0
s=0 r=0  q=1 nq=0
```

第二行和第四行的输入完全相同，都是 S 和 R 为 0，输出却不同，取决于上一次是复位还是置位。这就是记忆：输出不仅取决于此刻的输入，还取决于电路过去经历了什么，电路有了状态。

第五行暴露了 SR 锁存器的问题。S 和 R 同时为 1 时两个门的输出都是 0，Q 和它的“反相”相等，这个输出没有意义。更糟的是，两个输入同时变回 0 的时候，两个门同时看到输入全是 0，同时想把输出翻成 1，翻过去之后又同时翻回 0：

```python
sim.set({"s": 1, "r": 1}); sim.settle()
sim.set({"s": 0, "r": 0})
print("同时松开", sim.watch(["q", "nq"], 4))
```

```text
同时松开 {'q': [0, 1, 0, 1, 0], 'nq': [0, 1, 0, 1, 0]}
```

在模拟器里是严格的同步振荡，在真实的电路里，两个门不可能完全一样快，慢的那一个会输掉，最后停在哪一个状态是随机的，这个现象叫作竞争（race）。使用者必须保证 S 和 R 不同时为 1，这个负担是下一步要消除的。

## D 锁存器

SR 锁存器有两个缺点：必须避免 S 和 R 同时为 1，而且输入一变输出就跟着变，没有办法规定“什么时候记”。D 锁存器（D latch）用两个门同时解决这两个问题。它只有两个输入，数据 D 和使能 E（enable）：E 为 1 时，Q 跟随 D；E 为 0 时，Q 保持。

![D 锁存器。黑色的是上一步的 SR 锁存器，蓝色的是新加的两个反相器和两个或非门。E 为 0 时 R 和 S 都是 0，锁存器保持；E 为 1 时 R 和 S 恰好一个是 D、一个是 D 的反相。](fig/dlatch.svg){width=78%}

新加的门保证两件事。E 为 0 时 S 和 R 都被压成 0，锁存器处于保持状态。E 为 1 时，S 等于 D，R 等于 D 的反相，二者永远不会同时为 1，于是上一步的非法输入再也不会出现，Q 就是 D。

```python
from srlatch import sr_latch

def d_latch(c, d, e, p=""):
    """电平敏感的 D 锁存器。使能 e 为 1 时 q 跟随 d，为 0 时保持。
    在 SR 锁存器前面加两个反相器和两个或非门，让 s 是 e 与 d，r 是 e 与非 d，二者不会同时为 1。"""
    nd, ne = c.nor(d, d), c.nor(e, e)        # d 和 e 的反相
    s = c.nor(nd, ne)                        # e 且 d
    r = c.nor(d, ne)                         # e 且非 d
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

```text
d=1 e=1  q=1
d=0 e=1  q=0
d=1 e=0  q=0
d=0 e=0  q=0
d=1 e=1  q=1
```

E 为 1 时 Q 跟着 D 走，E 为 0 时无论 D 是什么，Q 都保持原来的值。因为 E 为 1 期间输入的变化会直接传到输出，D 锁存器叫作电平敏感（level-sensitive）的，也叫透明锁存器。这对记住一个值足够了，却有一个致命的问题：把锁存器的输出经过一些组合逻辑再接回它自己的输入，是处理器里随处可见的结构，比如 PC 加 4 再写回 PC。

```python
c = Net("e")
d_latch(c, c.nor("q", "q"), "e")
sim = Sim(c)
sim.set({"e": 1})
print("透明时的反馈环", sim.watch(["q"], 24)["q"])
```

```text
透明时的反馈环 [0, 0, 0, 0, 1, 1, 1, 0, 0, 0, 0, 0, 1, 1, 1, 0, 0, 0, 0, 0, 1, 1, 1, 0, 0]
```

E 为 1 的整段时间里，新值绕了一圈又回到输入，再绕一圈，输出一直在翻转。要让每个周期只更新一次，必须让输入在更新的瞬间“关门”，不让它再绕回来。

## 边沿触发的 D 触发器

解决的办法是把两个 D 锁存器串联起来，让它们的使能互为相反：第一个叫主锁存器（master），时钟为 0 时透明；第二个叫从锁存器（slave），时钟为 1 时透明。在任何时候，两个锁存器中至少有一个是关着的，数据没有办法从输入一路穿到输出。

![主从结构的 D 触发器。黑色的是上一步的 D 锁存器，充当从锁存器；蓝色的是新加的主锁存器和使能端的反相器。](fig/dff-ms.svg){width=70%}

时钟为 0 时，主锁存器跟随 D，从锁存器保持，输出 Q 不变。时钟从 0 变到 1 的瞬间，主锁存器关闭，记下此刻的 D；从锁存器同时打开，把主锁存器里的值送到 Q。之后时钟保持为 1，主锁存器已经关闭，D 怎么变都不起作用。结果是 Q 只在时钟上升沿那一刻更新，更新成上升沿之前的 D，这样的元件叫作边沿触发的 D 触发器（edge-triggered D flip-flop）。

```python
from dlatch import d_latch

def dff(c, d, clk, p=""):
    """上升沿触发的 D 触发器，由两个 D 锁存器串联而成。
    时钟为 0 时主锁存器透明、从锁存器保持；时钟为 1 时主锁存器保持、从锁存器透明。
    输出线固定叫 p + "q"，所以环路里的门可以在触发器建好之前就引用它。"""
    start = len(c.gates)
    nclk = c.nor(clk, clk)
    qm, _ = d_latch(c, d, nclk, p + "m.")    # 主锁存器
    q, _ = d_latch(c, qm, clk, p)            # 从锁存器
    c.flops.append((d, q, list(c.gates)[start:]))
    return q
```

触发器一共 13 个门：1 个时钟反相器加两个各 6 个门的 D 锁存器。输出线固定叫 `p + "q"`，因为环路里的门要在触发器建好之前就引用它的输出。模拟器随之加入了时钟。`cycle` 走完一个时钟周期：先在时钟为 0 时放好输入，再让时钟上升、下降，每次变化之后都等电路稳定：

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

```python
c = Net("d", "clk")
dff(c, "d", "clk")
sim = Sim(c)
for d in (1, 0, 1, 1, 0):
    cycle(sim, {"d": d})
    print(f"一个周期之后 d={d} q={sim.wires['q']}")
```

```text
一个周期之后 d=1 q=1
一个周期之后 d=0 q=0
一个周期之后 d=1 q=1
一个周期之后 d=1 q=1
一个周期之后 d=0 q=0
```

下面的波形来自模拟器，同时给出了数据 D、时钟、主锁存器的输出和触发器的输出。D 在时钟为 0 时就变成了 1，主锁存器随之跟上，但 Q 要等到上升沿之后才变；上升沿之后 D 变回 0，主锁存器没有受影响，Q 仍然是 1；时钟下降之后主锁存器才跟上 D，Q 直到下一个上升沿才变回 0。从上升沿到 Q 变化经过了 4 个时间单位，这个延迟叫作时钟到输出延迟（clock-to-Q delay）。

![模拟器给出的触发器波形，数据在 fig/wave.json 中，由 test.py 检查与模拟结果一致。](fig/dff-wave.svg){width=92%}

触发器可以放心地把输出取反接回输入：

```python
c = Net("clk")
dff(c, c.nor("q", "q"), "clk")
sim = Sim(c)
flips = []
for _ in range(6):
    cycle(sim, {})
    flips.append(sim.wires["q"])
print("触发器的反馈环", flips)
```

```text
触发器的反馈环 [1, 0, 1, 0, 1, 0]
```

每个周期恰好翻转一次，不再像透明的锁存器那样一直振荡。这是时序逻辑里最重要的一个事实：触发器把时间切成了一个个离散的周期，每个周期里，组合逻辑看到的状态是不变的，算出下一个状态，在下一个上升沿一起写入。

## 带使能的寄存器

触发器每个周期都会采样，可是处理器里的寄存器多数时候要保持原值，只在指令要求写入时才更新。办法是在触发器前面加一个二选一选择器：使能 en 为 0 时，选择器把触发器自己的输出送回输入，下一个上升沿采到的就是原来的值；en 为 1 时选择器送入新数据。并列多个这样的单元，共用 en 和时钟，得到 n 位的寄存器（register）。

![带使能的 3 位寄存器。黑色的是上一步的触发器，蓝色的是新加的选择器、反馈线和使能线。](fig/register.svg){width=60%}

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

选择器用的是“门电路与组合逻辑”里的 `mux2`，所以一位寄存器共 17 个门，其中 13 个在触发器里，4 个在选择器里。`qnames` 给出各位输出线的名字，反馈线和后面的寄存器堆要靠它们互相引用。

## 计数器

3.2.1 的第 0 步是一台只会数数的机器：每个周期 PC 加 4。现在可以把它的硬件搭出来了。一个计数器（counter）由一个寄存器和一个加一电路组成，寄存器的输出经过加一电路回到自己的输入，每个时钟上升沿寄存器就换成加 1 之后的值。再加一个清零信号，通电之后才能让它从 0 开始数。

![计数器。黑色的是上一步的寄存器，蓝色的是新加的加一电路和清零门。用作程序计数器时，它就是 3.2.1 第 0 步的硬件。](fig/counter.svg){width=70%}

加一电路不需要完整的加法器。二进制数加 1 时，最低位一定翻转，其余各位翻转的条件是比它低的各位全是 1，所以每一位只需要一个异或门，再加一个与门把进位向上传。完整的加法器是下一小节“运算电路”的内容。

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

```python
c = Net("clk", "reset")
qs = counter(c, "clk", "reset", 4)
sim = Sim(c)
cycle(sim, {"reset": 1})
values = []
for _ in range(18):
    cycle(sim, {"reset": 0})
    values.append(sum(sim.wires[q] << i for i, q in enumerate(qs)))
print("计数器", values)
```

```text
计数器 [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 0, 1, 2]
```

数到 15 之后下一个周期回到 0，计数器是模 2 的 n 次方的。3.2.1 里 PC 每个周期加 4，指令是按 4 字节对齐的，PC 的低两位恒为 0，只需要让计数器数高位，低两位直接接 0 就够了；`test.py` 检查了这样得到的 PC 依次是 0、4、8、12。这里要注意加一电路里进位是一级一级传上去的，位数越多，最长的路径越长。这一点在本小节的最后一步会用到。

## 寄存器堆

3.2.1 里 `add rd, rs1, rs2` 一个周期里要读出两个寄存器，写入一个寄存器。有两个读口、一个写口的寄存器堆（register file）就是做这件事的。把 32 个 32 位的寄存器排成一列，要增加的只有两种电路，都是“门电路与组合逻辑”里学过的。

![两个读口、一个写口的寄存器堆。黑色的是上一步的寄存器，蓝色的是新加的写译码器、读选择器和恒为 0 的 x0。](fig/regfile.svg){width=80%}

写的一侧，写地址 rd 经过译码器得到 32 根线，其中恰有一根为 1，再与写使能 we 相与，得到每个寄存器自己的使能；写数据同时送到所有寄存器的数据端，只有被使能的那个寄存器会在上升沿装入它。读的一侧，每个读口是一个 32 选 1 选择器，用 5 位读地址做选择：先用地址的最低位在相邻两个寄存器之间选，再用次低位，一共 5 级二选一，选择器的树形结构由 `mux_tree` 搭出。读口里没有触发器，是纯组合逻辑，读地址一变，读出的数据随之而变，不需要等时钟。

x0 在 RISC-V 里恒为 0，写入 x0 没有任何效果。在硬件里最省事的做法是根本不给它放触发器，读选择器的这一路直接接到恒为 0 的线上，写使能自然也就用不上了。没有输入的与非门恒为 0，用它当作常数 0。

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
    zero = c.nand()                           # 没有输入的与非门恒为 0
    sel = decoder(c, rd)
    regs = [[zero] * len(wdata)]
    for i in range(1, 2 ** len(rd)):
        regs.append(register(c, clk, and_(c, sel[i], we), wdata, f"{p}{i}."))
    return mux_tree(c, rs1, regs), mux_tree(c, rs2, regs)
```

怎样确认它与 3.2.1 里的寄存器堆行为一致？3.2.1 的 `s2.c` 里，寄存器堆就是两句话：先读出 `x[rs1]` 和 `x[rs2]`，再在 `rd` 不是 0 时写入 `x[rd]`。`code/regfile_ref.c` 把这两句原样放进一个小程序，逐周期读入 rs1、rs2、rd、we 和数据，打印两个读口读到的值：

```c
  while (scanf("%u %u %u %u %x", &rs1, &rs2, &rd, &we, &data) == 5) {
    uint32_t a = x[rs1], b = x[rs2];   // 寄存器堆的两个读口
    if (we && rd != 0) x[rd] = data;   // 寄存器堆的写口；x0 恒为 0
    printf("%x %x\n", a, b);
  }
```

测试程序先把 x1 到 x31 各写一遍，再往 x0 写 `0xdeadbeef`，最后随机生成 150 个周期的读写，同时驱动门级寄存器堆和这个 C 程序，要求每个周期两个读口读出的值逐个相同。这个门级寄存器堆有约 2.3 万个门，其中约四分之三是 31 × 32 个触发器和各自的选择器。测试还检查了几个特别的情形。x0 总是读出 0。同一周期里往一个寄存器写、同时读它，读到的是旧值，新值要到下一个周期才能读到，这与 C 里先读后写的顺序一致，因为写发生在时钟的上升沿。

## SRAM 存储阵列

寄存器堆里每个位要一个触发器和一个选择器，十几个门，只适合存几十个字。要存几千到几百万个字，需要密度高得多的存储阵列。静态随机访问存储器（static random-access memory，SRAM）的存储单元只有 6 个晶体管：4 个晶体管构成两个首尾相接的反相器，它们记住一个比特，和上面搭出的锁存器是同一个原理；另外 2 个是存取晶体管，栅极接字线（word line），把单元接到一对位线（bit line）上。

![6 管 SRAM 单元。两个反相器首尾相接存一位，字线 WL 打开两个存取晶体管，把存储的值和它的反相接到位线上。](fig/sram-cell.svg){width=52%}

单元排成二维阵列：同一行的单元共用一根字线，同一列的单元共用一对位线。读的时候，先把位线预充到高电压，行译码器根据地址的高位选中一根字线，这一行所有单元的存取晶体管导通，每个单元按自己存的值把它那一对位线中的一根拉低一点，位线末端的读出放大器检测这点微小的差别，把它放大成完整的 0 或 1，列选择器再根据地址的低位选出需要的几位。写的时候，用强驱动把位线拉到要写的值，字线打开，位线的值就压过单元里原来的值。

![SRAM 阵列。行译码器选中一根字线，读出放大器和列选择器取出位线上的数据。](fig/sram-array.svg){width=60%}

寄存器堆本质上也是一个阵列，只是它的单元是触发器，而且有多个读口，所以更大、更快。缓存和片上缓冲区用的都是 SRAM，见“存储层次”一节；每位只需要一个晶体管和一个电容的动态存储器（DRAM）见“内存与存储技术”一节。

## 有限状态机：串口接收器

前面已经有了触发器，也有了组合逻辑，两者合起来就能做出任何按时钟推进的数字系统。设计这样的系统有一套固定的方法，叫作有限状态机（finite state machine，FSM）：先写出系统有哪些状态，再写出每个状态在每种输入下转到哪个状态、输出什么，然后给状态编码，用状态寄存器存状态，用组合逻辑算出下一个状态和输出。

用一个例子来练习。串口（UART）上，发送方把一个字节串行地逐位发出：线路空闲时一直是 1；一帧从一个为 0 的起始位开始，接着是 8 个数据位，最低位在先，最后是一个为 1 的停止位。接收方的任务是在线路上识别出每一帧，收到完整的字节。为了让例子短小，假设时钟的每个周期正好对应线路上的一位。（真实的接收器用比位速率快 16 倍的时钟，在每一位的中央采样，原理没有区别。）

接收器有三个状态。空闲状态等待起始位，收数据位状态正在接收 8 个数据位，停止位状态检查帧的最后一位。空闲状态下 rx 为 1 就继续等待，为 0 说明起始位到了，进入收数据位。收数据位状态下每个周期把 rx 移进移位寄存器，数满 8 位之后进入停止位。停止位状态下，如果 rx 为 1，一帧收完整了，输出 done，否则是帧错误，不输出 done；无论哪种情形，下一个周期都回到空闲。

![串口接收器的状态转移图。每个圆圈是一个状态，每条带箭头的弧线是一次转移，旁边写着转移的条件。](fig/fsm-diagram.svg){width=92%}

“收到第几位”要用计数器记住，所以状态由两部分组成：阶段 phase（空闲、收数据位或停止位）和已经收到的数据位数 count。状态转移函数 `next_state` 把当前状态和输入 rx 映射到下一个状态和两个输出：shift 为 1 表示这一位要移进移位寄存器，done 为 1 表示字节有效。`run` 让它读一串 rx 并收集字节，`frame` 生成一个字节对应的一帧：

```python
from itertools import product
from sim import Net
from dff import dff
from register import register, qnames
from simplify import from_table_simplified

# 串口接收器。线路空闲时一直是 1；一帧从一个为 0 的起始位开始，
# 接着是 8 个数据位，最低位在先，最后是一个为 1 的停止位。
# 这里假设时钟的每个周期正好对应线路上的一位，每个周期在位的中央采样一次 rx。
# 状态由阶段 phase 和已经收到的数据位数 count 组成。
IDLE, DATA, STOP = 0, 1, 2

def next_state(phase, count, rx):
    """状态转移函数：由当前状态和输入 rx 给出下一个状态和两个输出。
    shift 为 1 表示这个周期的 rx 要移进移位寄存器；
    done 为 1 表示一帧刚好完整地收完，移位寄存器里的字节有效。"""
    shift = int(phase == DATA)
    done = int(phase == STOP and rx == 1)
    if phase == DATA:
        nphase, ncount = (STOP, 0) if count == 7 else (DATA, count + 1)
    elif phase == IDLE and rx == 0:
        nphase, ncount = DATA, 0          # 起始位
    else:
        nphase, ncount = IDLE, 0          # 空闲时保持；停止位之后回到空闲
    return nphase, ncount, shift, done

def run(rx_bits):
    """让状态机读完一串 rx，返回收到的字节的列表。"""
    phase, count, byte, got = IDLE, 0, 0, []
    for rx in rx_bits:
        nphase, ncount, shift, done = next_state(phase, count, rx)
        if shift: byte = (byte >> 1) | (rx << 7)      # 新的一位从高端移进来
        if done: got.append(byte)
        phase, count = nphase, ncount
    return got

def frame(byte):
    """一个字节对应的一帧：起始位、从低位到高位的 8 个数据位、停止位。"""
    return [0] + [(byte >> i) & 1 for i in range(8)] + [1]
```

用状态转移函数写出的是系统的规格，可以单独测试。`test.py` 检查了每个状态的转移，收到全部 256 个字节，以及停止位出错的帧被丢弃。

```python
print("串口接收器", [hex(b) for b in run([1, 1] + frame(0xA5) + [1] + frame(0x3C) + [1])])
```

```text
串口接收器 ['0xa5', '0x3c']
```

规格写好之后，实现就是机械的。phase 用 2 位、count 用 3 位，一共 5 位状态；把状态和 rx 一共 6 个比特当作输入，穷举 64 种取值，对每种取值调用 `next_state`，得到 7 个输出（下一个状态的 5 位，加 shift 和 done）各自的真值表；每张真值表交给“门电路与组合逻辑”里的 `from_table_simplified`，生成化简过的两级与非门电路；再把电路的输出接到 5 个触发器上。`from_table_simplified` 生成的是一个独立的组合电路，`embed` 负责把它的门复制进接收器的网表，并把它的输入接到状态寄存器和 rx 上。数据通路部分是一个 8 位的带使能移位寄存器，使能就是 shift，每一位换成高一位的值，最高位换成 rx，这样 8 次移位之后第一个收到的位正好在最低位。

![状态机的硬件实现。黑色的状态寄存器是上面各步搭出的触发器，蓝色的是由真值表生成的次态逻辑和输出逻辑。](fig/fsm-hw.svg){width=62%}

```python
def embed(net, c, ins):
    """把组合电路 c 的全部门复制进网表 net，c 的输入线依次接到 ins，返回它的输出线。"""
    rename = dict(zip(c.inputs, ins))
    for out, (kind, srcs) in c.gates.items():
        rename[out] = net.gate(kind, *[rename[w] for w in srcs])
    return [rename[w] for w in c.outputs]

# 用硬件实现：状态寄存器加上由真值表生成的组合逻辑。
# 状态编码是 phase 的两位加 count 的三位，一共 5 位，最高位在前。
def receiver(c, clk, rx):
    """在网表 c 中搭出接收器，返回 (移位寄存器各位, done 线)。"""
    state = qnames("st", 5)                    # p1 p0 c2 c1 c0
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

整个接收器共 239 个门，其中 38 个是由真值表生成的组合逻辑，其余是触发器和移位寄存器。测试用两种办法检查它：一是给它一串随机插入空闲位的帧，收到的字节与软件状态机相同；二是给它 600 个随机的 rx，每个周期比较状态寄存器的 5 位、done 输出与 `next_state` 的结果，逐周期相同。通电之后状态寄存器里的值是不确定的，真实的芯片要有一个复位信号把它清成空闲；模拟器的初始状态恰好是 0，所以这里省去了。

状态机在计算机里无处不在。上一步的计数器就是一台最简单的状态机，它的状态是计数值；3.2.1 第 9 步里多周期处理器的微程序控制器，是状态为微程序计数器、次态逻辑是控制存储器的状态机；缓存控制器、总线协议、内存控制器都是由状态机实现的。

## 建立时间与保持时间

前面一直假设时钟上升沿到来时，D 是稳定的 0 或 1。触发器的实际行为在 D 恰好在上升沿附近变化时就不再有保证。触发器要求 D 在上升沿之前至少稳定一段时间，叫作建立时间（setup time）；在上升沿之后还要继续保持稳定一段时间，叫作保持时间（hold time）。这两段时间合起来在上升沿两侧形成一个窗口，窗口里 D 不能变化。

![建立时间与保持时间。上图中 D 在窗口之外变化，触发器正确采样；下图中 D 在窗口之内变化，输出不确定。](fig/setup.svg){width=56%}

我们的触发器可以直接把窗口测出来。`sample` 让触发器先存下 `old`，再让 D 在相对于上升沿的 t 时刻翻成相反的值，看上升沿之后触发器里是什么：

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
    cycle(sim, {"d": old})                       # 先把 old 存进去
    for time in range(min(t, 0), max(t, 0) + 1):
        if time == t:  sim.set({"d": 1 - old})
        if time == 0:  sim.set({"clk": 1})
        sim.tick()
    try: sim.settle()
    except Oscillation: return "osc"
    return "new" if sim.wires[q] == 1 - old else "old"
```

```python
print("数据变化的时刻 t 与结果", [(t, sample(0, t)) for t in range(-2, 4)])
print("触发器的 clk 到 q 和建立时间", flop_timing())
```

```text
数据变化的时刻 t 与结果 [(-2, 'new'), (-1, 'new'), (0, 'osc'), (1, 'old'), (2, 'old'), (3, 'old')]
触发器的 clk 到 q 和建立时间 (4, 1)
```

这是 `old` 为 0 的结果。D 至少在上升沿之前 1 个时间单位变化，触发器一定取到新值，这就是建立时间；D 在上升沿之后 2 个时间单位才变化，触发器一定保持旧值，所以保持时间是 2 个时间单位；落在中间的 t 为 0 或 1 时，结果不可靠，在模拟器里表现为取到新值、旧值，或者两个锁存器里的环一直振荡。真实的电路里振荡不会永远持续，输出会在介于 0 和 1 之间的电压上停留一段随机长的时间，最后落到某一边，这个现象叫作亚稳态（metastability）。

建立时间和保持时间违例的补救方法很不一样。违例的路径太慢导致数据来不及建立时，把时钟周期放宽就能解决；保持时间不够，是数据变得太快，把时钟放慢没有任何帮助，只能在数据路径上加延迟，或者在设计阶段就避免。这个区别决定了芯片设计流程里“修时序”的做法。

## 最长路径决定时钟周期

现在可以回答 3.2.1 里留下的问题了：时钟周期要多长？

整个同步电路里，每一条路径都从某个触发器的输出出发，穿过一些组合逻辑，终止在某个触发器的输入。上升沿之后，信号先经过触发器的时钟到输出延迟，再经过组合逻辑，必须在下一个上升沿之前至少一个建立时间到达。所以时钟周期至少是这三段之和，对所有路径取最大值：

![最长组合路径决定时钟周期。蓝色的路径最长，一个周期要容得下时钟到输出延迟、最长路径和建立时间。](fig/sta.svg){width=78%}

这个分析不需要真的去模拟电路，只需要在图上求每个节点的最晚到达时间，叫作静态时序分析（static timing analysis，STA）。`arrival` 在有向无环图上做这件事：一个节点的最晚到达时间等于它最慢的那个前驱的到达时间加上它自己的延迟；`min_period` 取所有终点里最晚的一个，再加建立时间，并还原出最长路径。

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

对网表做静态时序分析时，把触发器当作路径的起点和终点：触发器内部的门不参与，触发器的输出线延迟为时钟到输出延迟，输入线延迟为 0，每个门的延迟是一个时间单位；时钟到输出延迟和建立时间则从上一节的模拟里测出。假设一个时间单位是 25 ps，就得到绝对的时间。

```python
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
```

```python
for n in (4, 8, 16, 32):
    c = Net("clk", "reset")
    counter(c, "clk", "reset", n)
    period, path = netlist_period(c)
    print(f"{n} 位计数器最短周期 {period} ps，最高频率 {mhz(period):.0f} MHz")
```

```text
4 位计数器最短周期 350 ps，最高频率 2857 MHz
8 位计数器最短周期 550 ps，最高频率 1818 MHz
16 位计数器最短周期 950 ps，最高频率 1053 MHz
32 位计数器最短周期 1750 ps，最高频率 571 MHz
```

计数器的位数越多，周期越长，因为进位是一级一级传上去的，最长路径几乎正比于位数。8 位计数器的最长路径是 100 ps 的时钟到输出延迟，加上 17 个门共 425 ps，再加 25 ps 的建立时间，一共 550 ps，上一节的图画的就是这条路径。想提高频率，要缩短最长路径，下一小节“运算电路”里的先行进位加法器就是为此而设计的。

静态时序分析给出的只是下限的估计，能不能相信它？可以直接在模拟器里验证。`counts_correctly` 用周期固定的时钟驱动计数器，一半时间为 1，一半时间为 0，看每个周期之后的计数对不对：

```python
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
```

```python
for n in (4, 8):
    c = Net("clk", "reset")
    counter(c, "clk", "reset", n)
    predicted = netlist_period(c)[0] // 25
    works = [p for p in range(6, 40) if counts_correctly(n, p)]
    print(f"{n} 位计数器：分析预测至少 {predicted} 个时间单位，模拟中最短的可用周期是 {works[0]}")
```

```text
4 位计数器：分析预测至少 14 个时间单位，模拟中最短的可用周期是 13
8 位计数器：分析预测至少 22 个时间单位，模拟中最短的可用周期是 21
```

分析的预测比真实能用的最短周期保守一个时间单位，周期取分析给出的值总是可用，比它短 2 个单位则一定不可用（`test.py` 对 4 位和 8 位的计数器检查了这一点）。静态时序分析的结果略保守，是它的特点：它看的是结构上最长的路径，不管这条路径在实际运行时会不会真被用到。

最后把同一个函数用在 3.2.1 的单周期处理器上。图里给出的部件延迟是教学中常用的典型值：取指 200 ps，读寄存器 100 ps，ALU 200 ps，访存 200 ps，写回 100 ps。把部件当作节点、信号的流向当作边：

```python
# 3.2.1 里的单周期处理器：每个功能部件的延迟（ps）和信号的流向。
# PC 是寄存器的输出，寄存器自己的开销在这里先取 0。
DELAY = {"PC": 0, "取指": 200, "读寄存器": 100, "ALU": 200, "访存": 200, "写回": 100}
PREDS = {"PC": [], "取指": ["PC"], "读寄存器": ["取指"], "ALU": ["读寄存器"],
         "访存": ["ALU"], "写回": ["ALU", "访存"]}      # add 的结果直接写回，lw 要经过访存
```

```python
print("单周期处理器", min_period(DELAY, PREDS, ["写回"], 0))
d = dict(DELAY, PC=100)
period, path = min_period(d, PREDS, ["写回"], 25)
print("加上寄存器的开销", period, "ps", f"{mhz(period):.0f} MHz")
```

```text
单周期处理器 (800, ['PC', '取指', '读寄存器', 'ALU', '访存', '写回'])
加上寄存器的开销 925 ps 1081 MHz
```

最长路径依次经过取指、读寄存器、ALU、访存、写回，是 `lw` 的路径，共 800 ps，对应 1250 MHz，这与 3.2.1 里的数字一致。`add` 的结果不经过访存，直接写回，它的路径是 600 ps，但是所有指令共用一个时钟，只能迁就最长的那条。如果加上本小节测出的寄存器开销，PC 的时钟到输出延迟 100 ps，写入寄存器堆的建立时间 25 ps，周期是 925 ps，最高频率约 1081 MHz。

3.2.1 提到的两条出路现在有了定量的理解。多周期处理器把一条指令拆成几步，每一步的组合逻辑变短，周期随之变短，代价是每步都要付一次寄存器的开销。流水线把五个部件之间都插上寄存器，每个周期的最长路径是最慢的那一级加上开销，约 200 + 125 = 325 ps，约 3 GHz，这就是“流水线”一节要展开的内容。

## 跨时钟域与同步器

前面所有的分析都假设整个系统只有一个时钟。真实的芯片上常常有多个时钟：处理器核、内存控制器、各种外设以各自的频率运行，信号在它们之间传递时就跨越了时钟域（clock domain）。接收方的触发器采样来自另一个时钟域的信号，这个信号什么时候变化与接收方的时钟毫无关系，迟早会落进建立时间和保持时间的窗口里，触发器进入亚稳态。

亚稳态不能完全避免，但它持续的时间越长，概率越小，而且是指数地减小。所以通用的做法是给它多一点时间：把输入先接一个触发器，再接第二个触发器，两个触发器用同一个本地时钟。第一个触发器可能进入亚稳态，但它有整整一个周期的时间去落到 0 或 1；到第二个触发器采样的时候，它的输入几乎一定已经稳定。这叫作两级同步器（two-flop synchronizer）。

![两级触发器同步器。第一级可能在亚稳态里停留，第二级在一个周期之后采样，那时第一级的输出已经稳定。](fig/sync.svg){width=76%}

同步器只适合一位的信号。如果把一个多位的数据逐位各接一个同步器，各位可能在不同的周期被采到，接收方会看到一个从来没有出现过的中间值。多位数据的办法是先在发送方用握手信号保证数据稳定，只把握手信号过同步器，或者用异步 FIFO，它的读写指针用格雷码（Gray code）编码，保证每次只有一位变化，再对指针过同步器。

::: 参见
想亲手搭一遍：Nand2Tetris 的第 3 章从一个现成的 D 触发器出发，在硬件描述语言中逐个搭出寄存器、计数器和各种大小的存储器；伯克利 CS61C 的实验和项目在 Logisim 里搭出寄存器、有限状态机和处理器的数据通路。
:::

## 参考来源

- 伯克利 CS61C《Great Ideas in Computer Architecture》：课程笔记 "Synchronous Digital Systems" 中的 "State Elements" 和 "Finite State Machines"，以及 "Timing" 一节中关于建立时间、保持时间和最大时钟频率的部分
- 苏黎世联邦理工学院《Digital Design and Computer Architecture》：2024 春 Lecture 10 "Sequential Circuits and Timing"，以及此后讲有限状态机和时序分析的几讲
- 《The Elements of Computing Systems》（Nand2Tetris）：第 3 章 "Sequential Logic"
- Sarah Harris、David Harris：《Digital Design and Computer Architecture》第 3 章 "Sequential Logic Design" 中讲锁存器和触发器、有限状态机、时序分析、亚稳态和同步器的各节；第 5 章 "Digital Building Blocks" 中的计数器、移位寄存器和存储阵列
- Neil Weste、David Harris：《CMOS VLSI Design》"Array Subsystems" 一章中的 SRAM 单元、阵列和读写操作，"Sequential Circuit Design" 一章中的建立时间、保持时间和同步器
- John Hennessy、David Patterson：《Computer Organization and Design: RISC-V Edition》第 4 章 "The Processor" 中关于时钟周期由最长路径决定的讨论，以及附录 "The Basics of Logic Design" 中关于时钟、锁存器和触发器的部分
- 亚稳态与同步器：Ginosar, "Metastability and Synchronizers: A Tutorial", IEEE Design & Test of Computers, 2011

本小节的图均为本书自绘，源文件在 `fig/` 目录；代码在 `code/` 目录。
