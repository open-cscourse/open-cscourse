# 门电路与组合逻辑

## CMOS 反相器由一个 pMOS 和一个 nMOS 组成

<!-- 大纲 从开关到门 -->

::: {.并排 left=40%}
![](fig/switch.svg){width=62%} ![](fig/cmos-inv.svg){width=46%}

```python
# 开关级模型。开关网络用嵌套的元组表示：
#   ("n", "A") 是栅极接信号 A 的 nMOS，A 为 1 时导通；
#   ("p", "A") 是栅极接信号 A 的 pMOS，A 为 0 时导通；
#   ("series", x, y) 把子网络 x 和 y 串联，("parallel", x, y) 把它们并联。

def conducts(net, v):
    """在输入取值 v 下，开关网络 net 的两端是否导通。
    v 是信号名到 0 或 1 的字典。"""
    kind, *rest = net
    if kind == "n": return v[rest[0]] == 1
    if kind == "p": return v[rest[0]] == 0
    parts = [conducts(x, v) for x in rest]
    return all(parts) if kind == "series" else any(parts)

def gate_output(pull_up, pull_down, v):
    """上拉网络接在电源与输出之间，下拉网络接在输出与地之间，
    二者恰有一个导通，输出就是确定的 0 或 1。"""
    up, down = conducts(pull_up, v), conducts(pull_down, v)
    assert up != down, "上拉与下拉网络必须一个导通、一个断开"
    return 1 if up else 0

INV_UP, INV_DOWN = ("p", "A"), ("n", "A")
```
:::

nMOS 在栅极为 1 时导通，pMOS 在栅极为 0 时导通。无论输入是什么，上拉和下拉网络总是恰有一个导通，输出因此始终是确定的 0 或 1。

## 与非门和或非门的上拉网络是下拉网络的对偶

::: {.并排 left=40%}
![](fig/cmos-nand.svg){width=48%} ![](fig/cmos-nor.svg){width=48%}

```python
from inverter import conducts, gate_output

def dual(net):
    """对偶网络：串联与并联互换，nMOS 与 pMOS 互换。"""
    kind, *rest = net
    if kind == "n": return ("p", *rest)
    if kind == "p": return ("n", *rest)
    swapped = "parallel" if kind == "series" else "series"
    return (swapped, *[dual(x) for x in rest])

def transistors(net):
    """网络中的晶体管数，也就是 n 和 p 开关的个数。"""
    kind, *rest = net
    if kind in ("n", "p"): return 1
    return sum(transistors(x) for x in rest)

def cmos_gate(pull_down, v):
    """只需给出下拉网络，上拉网络取它的对偶。"""
    return gate_output(dual(pull_down), pull_down, v)

NAND = ("series", ("n", "A"), ("n", "B"))
NOR  = ("parallel", ("n", "A"), ("n", "B"))
```
:::

串联的 nMOS 构成与非门，并联的 nMOS 构成或非门，二者都只用 4 个晶体管。一级 CMOS 电路总是反相的，所以基本的门是“与非”和“或非”。

## 用网表表示电路

<!-- 大纲 用门表达任意函数 -->

::: {.并排 left=40%}
![](fig/netlist-net.svg){width=100%}

```python
from itertools import product

# 门的类型。输入端数不限；
# 没有输入时，与非门输出 0，或非门输出 1。
GATES = {
    "nand": lambda *v: 1 - all(v),
    "nor":  lambda *v: 1 - any(v),
}

class Circuit:
    def __init__(self, *inputs):
        self.inputs = list(inputs)
        self.gates = {}
        self.outputs = []

    def gate(self, kind, *ins):
        """加入一个门，返回它的输出线的名字。
        门只能连到已经存在的线，所以电路里没有环。"""
        known = self.inputs + list(self.gates)
        assert all(w in known for w in ins)
        out = f"g{len(self.gates)}"
        self.gates[out] = (kind, list(ins))
        return out

    def nand(self, *ins): return self.gate("nand", *ins)
    def nor(self, *ins):  return self.gate("nor", *ins)
```
:::

从这一页起，门是黑盒，电路是一张网表。门只能连到已有的线，所以电路里没有环，网表的顺序就是求值的顺序。

## 求值并穷举真值表

::: {.并排 left=36%}
![](fig/netlist-table.svg){width=100%}

```python
    def evaluate(self, values):
        """给定输入线的取值，算出每一根线的值。
        字典按插入顺序遍历，正好是从输入到输出的顺序。"""
        wires = dict(values)
        for out, (kind, ins) in self.gates.items():
            wires[out] = GATES[kind](*[wires[w] for w in ins])
        return wires

    def __call__(self, *bits):
        wires = self.evaluate(dict(zip(self.inputs, bits)))
        return tuple(wires[w] for w in self.outputs)

    def truth_table(self):
        """穷举全部输入组合，返回 (输入, 输出) 的列表。
        第一个输入是最高位。"""
        n = len(self.inputs)
        return [(bits, self(*bits)) for bits in product((0, 1), repeat=n)]

    def size(self):
        return len(self.gates)

def check(c, spec):
    """穷举所有输入，检查电路的输出是否与 Python 函数 spec 一致。"""
    for bits, outs in c.truth_table():
        want = tuple(spec(*bits))
        assert outs == want, f"输入 {bits}：电路输出 {outs}，应为 {want}"
```
:::

求值只需按网表的顺序遍历一次。穷举所有输入得到真值表，再与规格函数逐行比较，就是本小节每个电路的测试方法。

## 只用与非门搭出所有的门

::: {.并排 left=46%}
![](fig/nandgates.svg){width=100%}

```python
# 只用与非门搭出其他逻辑。每个函数在电路 c 里加入若干个门，
# 并返回结果那根线的名字。

def not_(c, a):
    return c.nand(a, a)

def and_(c, *ins):
    return not_(c, c.nand(*ins))

def or_(c, *ins):
    return c.nand(*[not_(c, a) for a in ins])

def xor_(c, a, b):
    n = c.nand(a, b)
    return c.nand(c.nand(a, n), c.nand(b, n))
```
:::

与非门的两个输入接在一起是非门，与非之后再取反是与门，先取反再与非是或门，这是德摩根定律的应用。

## 从真值表自动生成积之和电路

::: {.并排 left=40%}
![](fig/sop-raw.svg){width=100%}

```python
from gates import Circuit
from compose import not_

# 乘积项用字符串表示，第 i 个字符对应第 i 个输入：
# "1" 表示该输入以原变量出现，"0" 表示以反变量出现，
# "-" 表示不出现。例如 "01-" 表示（非 a）与 b，与 c 无关。

def minterms(table):
    """真值表中每个输出为 1 的行对应一个最小项，
    它包含全部输入变量。"""
    n = len(table).bit_length() - 1
    return [format(i, f"0{n}b") for i, v in enumerate(table) if v]

def build_sop(c, terms):
    """把乘积项的和实现为两级与非门，返回输出线。"""
    inverted = {}
    def literal(i, ch):
        w = c.inputs[i]
        if ch == "1": return w
        if w not in inverted: inverted[w] = not_(c, w)
        return inverted[w]
    products = []
    for t in terms:
        lits = [literal(i, ch) for i, ch in enumerate(t) if ch != "-"]
        products.append(c.nand(*lits))
    return c.nand(*products)

def from_table(names, table):
    """table[i] 是输入组合 i 对应的输出。
    组合的编号把第一个输入当作最高位。"""
    c = Circuit(*names)
    c.outputs.append(build_sop(c, minterms(table)))
    return c
```
:::

真值表中每个输出为 1 的行对应一个乘积项，各项相或即得函数。用两级与非门实现，多数表决函数需要 8 个门。

## 卡诺图把可以合并的项排成相邻的格子

<!-- 大纲 逻辑化简 -->

::: {.并排 left=40%}
![](fig/kmap-maj.svg){width=100%}

```python
from itertools import combinations
from gates import Circuit
from sop import minterms, build_sop

def merge(a, b):
    """如果两个乘积项恰好在一个位置上一个是 0、一个是 1，
    其余完全相同，就合并成一项，该位置记为 "-"。"""
    diff = [i for i in range(len(a)) if a[i] != b[i]]
    if len(diff) == 1 and "-" not in (a[diff[0]], b[diff[0]]):
        i = diff[0]
        return a[:i] + "-" + a[i + 1:]

def prime_implicants(terms):
    """反复合并相邻的项，直到不能再合并。
    合并不掉的项叫质蕴涵项，也就是卡诺图上最大的圈。"""
    level, primes = set(terms), set()
    while level:
        merged, used = set(), set()
        for a, b in combinations(sorted(level), 2):
            m = merge(a, b)
            if m:
                merged.add(m)
                used |= {a, b}
        primes |= level - used
        level = merged
    return primes

def covers(term, minterm):
    return all(t in ("-", m) for t, m in zip(term, minterm))
```
:::

按格雷码排列之后，相邻的两格只有一个变量不同，圈起相邻的 1 就是合并乘积项。图中三个圈分别对应 ab、ac 和 bc，它们都是不能再扩大的质蕴涵项。

## 选出一组质蕴涵项盖住全部最小项

::: {.并排 left=36%}
![](fig/sop-min.svg){width=100%}

```python
def gain(p, minterm_list):
    return sum(covers(p, m) for m in minterm_list)

def uncovered(minterm_list, chosen):
    return [m for m in minterm_list if not any(covers(p, m) for p in chosen)]

def simplify(minterm_list):
    """选出一组质蕴涵项盖住所有最小项：
    先选必不可少的，再贪心地补上盖得最多的。"""
    primes = sorted(prime_implicants(minterm_list))
    chosen = []
    for m in minterm_list:
        owners = [p for p in primes if covers(p, m)]
        if len(owners) == 1 and owners[0] not in chosen:
            chosen.append(owners[0])
    left = uncovered(minterm_list, chosen)
    while left:
        best = max(primes, key=lambda p: gain(p, left))
        chosen.append(best)
        left = uncovered(left, [best])
    return chosen

def from_table_simplified(names, table):
    c = Circuit(*names)
    c.outputs.append(build_sop(c, simplify(minterms(table))))
    return c
```
:::

先选必不可少的质蕴涵项，再贪心地补足。多数表决函数从 8 个门化简成 4 个门，而且只有两级。

## 二选一多路选择器

<!-- 大纲 常用组合模块 -->

::: {.并排 left=46%}
![](fig/mux-mux.svg){width=100%}

```python
from compose import not_, xor_

def mux2_bus(c, s, xs, ys):
    """二选一选择器：s 为 0 时输出 xs，为 1 时输出 ys。
    xs、ys 是等宽的线列表，共用一个选择信号。"""
    ns = not_(c, s)
    outs = []
    for x, y in zip(xs, ys):
        outs.append(c.nand(c.nand(x, ns), c.nand(y, s)))
    return outs

def mux2(c, s, a, b):
    return mux2_bus(c, s, [a], [b])[0]
```
:::

选择信号决定哪一路通过。3.2.1 数据通路中的 BSel、WBSel 和 PCSel 都是这样的选择器，32 位的版本让一个选择信号控制 32 组门。

## 译码器

::: {.并排 left=36%}
![](fig/decoder.svg){width=100%}

```python
def decoder(c, sel):
    """译码器：sel 的值为 i 时，只有第 i 根输出线为 1。
    sel[0] 是最高位。"""
    n = len(sel)
    inv = [not_(c, s) for s in sel]
    outs = []
    for i in range(2 ** n):
        bits = format(i, f"0{n}b")
        # 第 i 根输出线为 1，当且仅当每一位都与 i 相符，
        # 也就是每个“不符”的信号都是 0
        wrong = [s if b == "0" else ns for s, ns, b in zip(sel, inv, bits)]
        outs.append(c.nor(*wrong))
    return outs
```
:::

译码器把 n 位的编号变成 2 的 n 次方根线，只有被选中的那一根为 1。寄存器堆的写使能和控制逻辑对 opcode 的译码都用到它。

## 相等比较器

::: {.并排 left=50%}
![](fig/equal.svg){width=100%}

```python
def equal(c, xs, ys):
    """相等比较器：对应位全部相同时输出 1。"""
    return c.nor(*[xor_(c, x, y) for x, y in zip(xs, ys)])
```
:::

每一位用异或比较，全部相同时或非门输出 1。3.2.1 里 beq 指令判断两个寄存器是否相等，用的就是这个部件。

## 组合电路的延迟由最长的路径决定

<!-- 大纲 延迟与毛刺 -->

::: {.并排 left=42%}
![](fig/mux-delay.svg){width=100%}

```python
from gates import GATES

def levels(c):
    """每根线的逻辑级数：输入线为 0，
    门的输出线比它最深的输入线多 1。"""
    lv = {w: 0 for w in c.inputs}
    for out, (kind, ins) in c.gates.items():
        lv[out] = 1 + max((lv[w] for w in ins), default=0)
    return lv

def depth(c):
    """最长路径上的门数。"""
    lv = levels(c)
    return max(lv[w] for w in c.outputs)

def critical_path(c):
    """返回最长路径上的线，从输入线一直到输出线。"""
    lv = levels(c)
    w = max(c.outputs, key=lv.get)
    path = [w]
    while w in c.gates and c.gates[w][1]:
        w = max(c.gates[w][1], key=lv.get)
        path.append(w)
    return path[::-1]
```
:::

每个门延迟一个单位，一根线的级数就是到它为止经过的最多的门数。关键路径决定时钟周期至少要多长。

## 路径长短不同会产生毛刺

::: {.并排 left=38%}
![](fig/glitch.svg){width=100%}

```python
def trace(c, old, new, wire, ticks):
    """每个门的延迟都是一个单位。输入在时刻 0 从 old 突变为 new，
    返回线 wire 在时刻 0 到 ticks 的取值。"""
    cur = c.evaluate(old)
    cur.update(new)
    history = [cur[wire]]
    for _ in range(ticks):
        prev, cur = cur, dict(new)
        for out, (kind, ins) in c.gates.items():
            cur[out] = GATES[kind](*[prev[w] for w in ins])
        history.append(cur[wire])
    return history
```
:::

s 由 1 变 0 时，经过反相器的路径比直连的路径长，输出在稳定之前短暂地变成 0。同步电路只在时钟沿读取输出，从而避开了毛刺。
