# 时序逻辑与状态机

“门电路与组合逻辑”一节里的电路都没有记忆，输入一变输出随之而变，什么也不会留下。可是 3.2.1 里的处理器每个周期都要记住程序计数器 PC 和 32 个寄存器的值，上一个周期算出的结果要留到下一个周期才用。用那些没有记忆的门怎样搭出能记住东西的电路，就是本小节要回答的问题。

办法只有一个，把门的输出接回它自己的输入，让电路里出现环。本小节沿这条线索一直搭到寄存器堆，也就是 3.2.1 里处理器的全部状态，由此得到一个适用于全部同步数字系统的框架，组合逻辑读入当前的状态和输入算出下一个状态，时钟的每个上升沿所有状态寄存器同时换成新的状态。最后回答 3.2.1 留下的问题，时钟周期为什么由最长的组合路径决定。

代码在 `code/` 目录下，建立在“门电路与组合逻辑”的门级模拟器之上，那一小节的 `gates.py`、`compose.py`、`modules.py`、`sop.py`、`simplify.py` 和 `timing.py` 原样复制过来。`python3 test.py` 运行全部测试，`python3 demo.py` 打印正文里的运行结果。

## 把输出接回输入

“门电路与组合逻辑”里的网表规定门只能连到已经存在的线，电路里因此没有环，网表的顺序就是求值的顺序。要搭有记忆的电路必须打破这条规定，最简单的反馈是把一个反相器的输出接回自己的输入：

![一个反相器的输出接回自己的输入。蓝色的反馈线是这一步新加的。](fig/loop.svg){width=36%}

这个电路没有稳定的状态：输出是 1，反相器就要把它变成 0；输出是 0，又要变回 1。门的输出不会在零时间内变化，于是它每经过一个门的延迟翻转一次，成了振荡器。模拟器要看到这个现象，需要两处改动。

第一，网表要允许有环，`Net` 的 `gate` 方法不再检查输入线是否存在，并且允许用 `name` 事先给输出线取名，这样环里靠后的门才能被先写出的门引用。

第二，有环的电路里没有“从输入到输出”的顺序，求值不能再沿网表走一遍。`Sim` 的 `tick` 改用“门电路与组合逻辑”里 `trace` 的办法，每个门延迟一个时间单位，每一拍所有的门同时根据上一拍的值算出新值；`settle` 一直走到没有线再变化为止。完整的 `Sim` 见 `code/sim.py`。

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

把一个或非门的两个输入都接到自己的输出上，就得到刚才的反相器：

```python
c = Net()
c.nor("x", "x", name="x")
print("反馈的反相器", Sim(c).watch(["x"], 6)["x"])
```

```text
反馈的反相器 [1, 0, 1, 0, 1, 0, 1]
```

输出每个时间单位翻转一次，`settle` 对它会抛出 `Oscillation`。

有环的电路刚通电时环里的值是不确定的，模拟器却需要一个起点，`power_on` 递归求值，绕回正在求值的那根线时先把它当作 0；后面的测试都不依赖这个初始值。

## SR 锁存器

把两个或非门的输出交叉接到对方的输入上，就得到最小的记忆元件，叫作 SR 锁存器（SR latch）。它的输入是置位端 S（set）和复位端 R（reset），输出是 Q 和它的反相。

![交叉耦合的或非门构成的 SR 锁存器，两个门都是这一步新加的。上面的门的输入是 R 和下面门的输出，下面的门反之。](fig/srlatch.svg){width=46%}

或非门在任一输入为 1 时输出 0，两个输入都是 0 时才输出 1。R 和 S 都是 0 时，每个门都相当于一个反相器，两个首尾相接的反相器有两个稳定的状态，电路停在原来那个上，这就是保持。S 为 1 而 R 为 0 时，下面的门输出 0，上面的门输入全 0 而输出 1，Q 变成 1；即使 S 变回 0，两个门仍互相维持对方的输出，这是置位。R 为 1 而 S 为 0 时对称，是复位。代码只有两行，两个门的输出线要用 `name` 事先取名：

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

第二行和第四行的输入相同，输出却不同，取决于上一次是置位还是复位。这就是记忆，输出不只取决于此刻的输入，还取决于电路过去经历了什么。

第五行暴露了它的问题。S 和 R 同时为 1 时两个门的输出都是 0，Q 和它的“反相”相等，这个输出没有意义；更糟的是两个输入同时变回 0 时，两个门同时把输出翻成 1，又同时翻回 0：

```python
sim.set({"s": 1, "r": 1}); sim.settle()
sim.set({"s": 0, "r": 0})
print("同时松开", sim.watch(["q", "nq"], 4))
```

```text
同时松开 {'q': [0, 1, 0, 1, 0], 'nq': [0, 1, 0, 1, 0]}
```

在模拟器里这是严格的同步振荡；真实的电路里两个门不可能一样快，慢的那一个会输掉，最后停在哪个状态是随机的，这叫作竞争（race）。使用者必须保证 S 和 R 不同时为 1，这个负担由下一步消除。

## D 锁存器

SR 锁存器有两个缺点，必须避免 S 和 R 同时为 1，而且输入一变输出就跟着变，没有办法规定“什么时候记”。D 锁存器（D latch）用四个门同时解决这两个问题，它只有数据 D 和使能 E（enable），E 为 1 时 Q 跟随 D，为 0 时保持。

![D 锁存器。黑色的是上一步的 SR 锁存器，蓝色的是新加的两个反相器和两个或非门。](fig/dlatch.svg){width=78%}

E 为 0 时新加的门把 S 和 R 都压成 0，锁存器保持；E 为 1 时 S 等于 D、R 等于 D 的反相，二者永远不会同时为 1，上一步的非法输入再也不会出现。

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

因为 E 为 1 期间输入的变化会直接传到输出，D 锁存器叫作电平敏感（level-sensitive）的，也叫透明锁存器。这对记住一个值足够了，却有一个致命的问题。把输出经过组合逻辑再接回输入，是处理器里随处可见的结构，比如 PC 加 4 再写回 PC：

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

E 为 1 的整段时间里，新值绕一圈回到输入，再绕一圈，输出一直在翻转。要让每个周期只更新一次，必须在更新的瞬间“关门”，不让新值绕回来。

## 边沿触发的 D 触发器

办法是把两个 D 锁存器串联，让它们的使能互为相反。主锁存器（master）在时钟为 0 时透明，从锁存器（slave）在时钟为 1 时透明，任何时候都至少有一个关着，数据没有办法从输入一路穿到输出。

![主从结构的 D 触发器。黑色的 D 锁存器充当从锁存器，蓝色的主锁存器和时钟反相器是新加的。](fig/dff-ms.svg){width=70%}

时钟为 0 时主锁存器跟随 D，从锁存器保持，Q 不变。时钟从 0 变到 1 的瞬间，主锁存器关闭并记下此刻的 D，从锁存器同时打开把这个值送到 Q；之后主锁存器一直关着，D 怎么变都不起作用。于是 Q 只在上升沿更新成上升沿之前的 D，这样的元件叫作边沿触发的 D 触发器（edge-triggered D flip-flop）。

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

触发器一共 13 个门，1 个时钟反相器加上两个各 6 个门的 D 锁存器。模拟器随之加入了时钟，`cycle` 走完一个时钟周期：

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

波形里 D 在时钟为 0 时就变成 1，主锁存器跟上，Q 却要等到上升沿之后再过 4 个时间单位才变，这个延迟叫作时钟到输出延迟（clock-to-Q delay）。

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

每个周期恰好翻转一次，不再像透明的锁存器那样一直振荡。这是时序逻辑里最重要的一个事实，触发器把时间切成了离散的周期，每个周期里组合逻辑看到的状态不变，算出的下一个状态在下一个上升沿一起写入。

## 带使能的寄存器

触发器每个周期都会采样，可是处理器里的寄存器多数时候要保持原值，只在指令要求写入时才更新。办法是在触发器前面加一个二选一选择器，en 为 0 时它把触发器自己的输出送回输入，上升沿采到的还是原来的值。并列多个这样的单元共用 en 和时钟，就是 n 位的寄存器（register）。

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

选择器用的是“门电路与组合逻辑”里的 `mux2`，所以一位寄存器共 17 个门。`qnames` 给出各位输出线的名字，反馈线和后面的寄存器堆靠它们互相引用。

## 计数器

3.2.1 的第 0 步是一台只会数数的机器，每个周期 PC 加 4，现在可以把它的硬件搭出来。计数器（counter）由一个寄存器和一个加一电路组成，寄存器的输出经过加一电路回到自己的输入，每个上升沿就换成加 1 之后的值；再加一个清零信号才能从 0 开始数。

![计数器。黑色的是上一步的寄存器，蓝色的是新加的加一电路和清零门。用作程序计数器时，它就是 3.2.1 第 0 步的硬件。](fig/counter.svg){width=70%}

加一电路不需要完整的加法器。二进制数加 1 时最低位一定翻转，其余各位翻转的条件是比它低的各位全是 1，所以每一位只要一个异或门，再加一个与门把进位向上传。完整的加法器在下一小节“运算电路”。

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

数到 15 之后回到 0，计数器是模 2 的 n 次方的。3.2.1 里指令按 4 字节对齐，PC 的低两位恒为 0，只要让计数器数高位、低两位接 0，`test.py` 检查了这样得到的 PC 依次是 0、4、8、12。加一电路里进位一级一级传上去，位数越多最长的路径越长，最后一步会用到这一点。

## 寄存器堆

3.2.1 里 `add rd, rs1, rs2` 一个周期要读出两个寄存器、写入一个寄存器，有两个读口和一个写口的寄存器堆（register file）就是做这件事的。把 32 个 32 位的寄存器排成一列，要增加的只有两种电路，都在“门电路与组合逻辑”里学过。

![两个读口、一个写口的寄存器堆。黑色的是上一步的寄存器，蓝色的是新加的写译码器、读选择器和恒为 0 的 x0。](fig/regfile.svg){width=80%}

写的一侧，写地址 rd 经过译码器得到 32 根线，其中恰有一根为 1，与写使能 we 相与就得到每个寄存器自己的使能；写数据同时送到所有寄存器，只有被使能的那个会在上升沿装入它。读的一侧，每个读口是一个由 `mux_tree` 搭出的 32 选 1 选择器，读地址的每一位控制一级二选一；读口是纯组合逻辑，地址一变数据随之而变。

x0 在 RISC-V 里恒为 0，写入它没有任何效果，所以硬件里最省事的做法是根本不给它放触发器，读选择器的这一路直接接到恒为 0 的线上，这条线由一个没有输入的与非门产生。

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

怎样确认它与 3.2.1 里的寄存器堆行为一致？`code/regfile_ref.c` 把 3.2.1 的 `s2.c` 里那两句话原样放进一个小程序，先读出 `x[rs1]` 和 `x[rs2]`，再在 `rd` 不是 0 时写入 `x[rd]`，逐周期打印两个读口读到的值：

```c
  while (scanf("%u %u %u %u %x", &rs1, &rs2, &rd, &we, &data) == 5) {
    uint32_t a = x[rs1], b = x[rs2];   // 寄存器堆的两个读口
    if (we && rd != 0) x[rd] = data;   // 寄存器堆的写口；x0 恒为 0
    printf("%x %x\n", a, b);
  }
```

测试程序把 x1 到 x31 各写一遍，往 x0 写 `0xdeadbeef`，再随机生成 150 个周期的读写，同时驱动这个约 2.3 万个门的门级寄存器堆和那个 C 程序，要求每个周期两个读口读出的值逐个相同。写发生在上升沿，所以同一周期里写又读一个寄存器读到的是旧值，与 C 里先读后写的顺序一致。

## SRAM 存储阵列

寄存器堆里每一位要十几个门，只适合存几十个字；要存几千到几百万个字，得用密度高得多的存储阵列。静态随机访问存储器（static random-access memory，SRAM）的存储单元只有 6 个晶体管，4 个构成两个首尾相接的反相器，与上面的锁存器同一个原理，记住一个比特，另外 2 个是存取晶体管，栅极接字线（word line），把单元接到一对位线（bit line）上。

![6 管 SRAM 单元。两个反相器首尾相接存一位，字线 WL 打开两个存取晶体管，把存储的值和它的反相接到位线上。](fig/sram-cell.svg){width=52%}

单元排成二维阵列，同一行共用一根字线，同一列共用一对位线。读的时候先把位线预充到高电压，行译码器选中一根字线，这一行的存取晶体管导通，每个单元把它那一对位线中的一根拉低一点，末端的读出放大器把这点差别放大成完整的 0 或 1；写的时候把位线强行拉到要写的值，字线一开就压过原来的值。

![SRAM 阵列。行译码器选中一根字线，读出放大器和列选择器取出位线上的数据。](fig/sram-array.svg){width=60%}

缓存和片上缓冲区用的都是 SRAM，见“存储层次”一节；每位只需要一个晶体管和一个电容的动态存储器（DRAM）见“内存与存储技术”一节。

## 有限状态机：串口接收器

有了触发器和组合逻辑，就能做出任何按时钟推进的数字系统。有限状态机（finite state machine，FSM）是设计这类系统的固定方法，先写出有哪些状态、每个状态在每种输入下转到哪里、输出什么，再给状态编码，用状态寄存器存状态，用组合逻辑算出次态和输出。

串口（UART）上，发送方把一个字节串行地逐位发出，线路空闲时一直是 1，一帧从一个为 0 的起始位开始，接着是 8 个数据位，最低位在先，最后是一个为 1 的停止位；接收方要识别出每一帧，收到完整的字节。为了让例子短小，假设时钟的每个周期正好对应线路上的一位。

接收器有三个状态。空闲状态等待起始位，rx 为 0 就进入收数据位状态；收数据位状态每个周期把 rx 移进移位寄存器，数满 8 位进入停止位状态；停止位状态下 rx 为 1 就输出 done，为 0 是帧错误，之后都回到空闲。

![串口接收器的状态转移图。每个圆圈是一个状态，每条弧线是一次转移，旁边写着条件。](fig/fsm-diagram.svg){width=92%}

“收到第几位”要用计数器记住，所以状态由阶段 phase 和已经收到的数据位数 count 两部分组成。状态转移函数 `next_state` 把当前状态和 rx 映射到下一个状态和两个输出，`run` 让它读一串 rx 并收集字节，`frame` 生成一个字节对应的一帧：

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

规格写好之后，实现就是机械的。phase 用 2 位、count 用 3 位，一共 5 位状态；把这 5 位和 rx 穷举 64 种取值分别调用 `next_state`，得到 7 个输出各自的真值表，交给“门电路与组合逻辑”里的 `from_table_simplified` 生成化简过的两级与非门电路，由 `embed` 复制进网表，输出接 5 个触发器。数据通路是一个 8 位带使能的移位寄存器，每一位换成高一位的值，最高位换成 rx，8 次移位之后第一个收到的位正好在最低位。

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

整个接收器共 239 个门，其中 38 个是真值表生成的组合逻辑。测试给它一串随机插入空闲位的帧，收到的字节与软件状态机相同；又给它 600 个随机的 rx，逐周期比较状态寄存器的 5 位和 done 与 `next_state` 的结果。通电之后状态寄存器里的值不确定，真实的芯片要有一个复位信号把它清成空闲。

状态机在计算机里无处不在。上一步的计数器就是最简单的一台，状态是计数值；3.2.1 第 9 步里多周期处理器的微程序控制器、缓存控制器和总线协议也都是状态机。

## 建立时间与保持时间

前面一直假设时钟上升沿到来时 D 是稳定的 0 或 1，D 恰好在上升沿附近变化时，触发器的行为就不再有保证。它要求 D 在上升沿之前稳定一段时间，叫作建立时间（setup time），在上升沿之后还要继续稳定一段时间，叫作保持时间（hold time），这两段时间在上升沿两侧形成一个窗口，窗口里 D 不能变化。

![建立时间与保持时间。上图中 D 在窗口之外变化，触发器正确采样；下图中 D 在窗口之内变化，输出不确定。](fig/setup.svg){width=56%}

我们的触发器可以直接把窗口测出来。`sample` 让 D 在相对于上升沿的 t 时刻翻转，看上升沿之后触发器里是什么：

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

这是 `old` 为 0 的结果。D 至少在上升沿之前 1 个时间单位变化，触发器一定取到新值，这就是建立时间；在上升沿之后 2 个时间单位才变化，一定保持旧值，所以保持时间是 2 个时间单位。落在中间时结果不可靠，模拟器里表现为取到新值、旧值或一直振荡；真实的电路里输出会在 0 和 1 之间的电压上停留一段随机长的时间才落到某一边，这叫作亚稳态（metastability）。

路径太慢、数据来不及建立时，放宽时钟周期就能解决；保持时间不够是数据变得太快，放慢时钟毫无帮助，只能在数据路径上加延迟。这个区别决定了芯片设计流程里“修时序”的做法。

## 最长路径决定时钟周期

现在可以回答 3.2.1 留下的问题了。同步电路里每一条路径都从某个触发器的输出出发，穿过组合逻辑，终止在某个触发器的输入；上升沿之后信号先经过时钟到输出延迟，再经过组合逻辑，必须在下一个上升沿之前至少一个建立时间到达。周期至少是这三段之和，并对所有路径取最大：

![最长组合路径决定时钟周期。蓝色的路径最长，一个周期要容得下时钟到输出延迟、最长路径和建立时间。](fig/sta.svg){width=78%}

这个分析不必真的模拟电路，只要在图上求出每个节点的最晚到达时间，叫作静态时序分析（static timing analysis，STA）。`arrival` 在有向无环图上做这件事，`min_period` 再取最晚的终点、加上建立时间，并还原出最长路径。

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

对网表做分析时把触发器当作路径的起点和终点，它内部的门不参与，输出线的延迟就是时钟到输出延迟，这个延迟和建立时间都从上一节的模拟里测出；一个时间单位取 25 ps。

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

计数器的位数越多周期越长，因为进位一级一级传上去，最长路径几乎正比于位数。8 位计数器的 550 ps 就是 100 ps 的时钟到输出延迟、17 个门的 425 ps 和 25 ps 的建立时间之和。想提高频率就要缩短最长路径，下一小节的先行进位加法器正是为此设计的。

这只是下限的估计，能不能相信它？`counts_correctly` 用周期固定的时钟驱动计数器，直接在模拟器里验证：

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

分析的预测比真实能用的最短周期保守一个时间单位，比它短 2 个单位则一定不可用（`test.py` 检查了这一点）。略保守是静态时序分析的特点，它看的是结构上最长的路径，不管运行时会不会真走到。

最后把同一个函数用在 3.2.1 的单周期处理器上，把功能部件当作节点、信号的流向当作边，延迟取教学中常用的典型值：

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

最长路径依次经过取指、读寄存器、ALU、访存、写回，是 `lw` 的路径，共 800 ps，对应 1250 MHz，与 3.2.1 里的数字一致；`add` 不经过访存，只有 600 ps，但所有指令共用一个时钟，只能迁就最长的那条。加上 PC 的时钟到输出延迟 100 ps 和寄存器堆的建立时间 25 ps，周期是 925 ps。

3.2.1 提到的两条出路现在有了定量的理解。多周期处理器把一条指令拆成几步，每一步的组合逻辑变短，周期随之变短，代价是每步都要付一次寄存器的开销；流水线在五个部件之间都插上寄存器，最长路径是最慢的那一级加上开销，约 325 ps，接近 3 GHz。

## 跨时钟域与同步器

前面的分析都假设整个系统只有一个时钟。真实的芯片上处理器核、内存控制器和各种外设以各自的频率运行，信号在它们之间传递就跨越了时钟域（clock domain）。来自另一个时钟域的信号什么时候变化与接收方的时钟无关，迟早会落进上面那个窗口，让触发器进入亚稳态。

亚稳态不能完全避免，但它持续的时间越长，概率越小，而且是指数地减小，所以通用的做法是给它多一点时间。把输入先接一个触发器，再接第二个，两者用同一个本地时钟，第一个可能进入亚稳态，却有整整一个周期落到 0 或 1，到第二个采样时输入几乎一定已经稳定，这叫作两级同步器（two-flop synchronizer）。它只适合一位的信号，多位的数据逐位各接一个同步器，各位可能在不同的周期被采到，接收方会看到一个从来没有出现过的中间值，所以要先在发送方用握手信号保证数据稳定。

![两级触发器同步器。第一级可能在亚稳态里停留，第二级在一个周期之后采样，那时第一级的输出已经稳定。](fig/sync.svg){width=76%}

::: 参见
想亲手搭一遍：Nand2Tetris 的第 3 章从一个现成的 D 触发器出发，在硬件描述语言中逐个搭出寄存器、计数器和各种大小的存储器；伯克利 CS61C 的实验在 Logisim 里搭出有限状态机和处理器的数据通路。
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
