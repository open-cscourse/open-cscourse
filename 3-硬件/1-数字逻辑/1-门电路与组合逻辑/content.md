# 门电路与组合逻辑

3.2.1 里的处理器由寄存器堆、ALU、选择器、比较器这些部件搭成，它们在那里是现成的方框。本小节要回答的问题是，这些方框里面是什么。答案一直追下去，是晶体管。本小节从一个晶体管开关出发，先搭出 CMOS 反相器、与非门和或非门，再说明用与非门可以搭出任何逻辑函数；然后讲怎样从真值表自动得到电路，怎样把电路化简；最后搭出处理器里最常用的三种部件，即多路选择器、译码器和相等比较器，并回答一个电路需要多长时间才能算出结果。

本小节讲的都是组合逻辑，也就是没有记忆的电路，输出只取决于此刻的输入。加法器和 ALU 在下一个小节“运算电路”里讲，能记住状态的电路在再下一个小节“时序逻辑与状态机”里讲。

全部代码在 `code/` 目录下，是一个用 Python 写的门级电路模拟器。每一步增加一个文件，后面的小节会在这些文件的基础上继续添加新的器件，所以模拟器尽量写得短小。`test.py` 用 `python3 test.py` 运行全部测试，`demo.py` 打印正文里用到的几个小例子的结果。

## 开关与 CMOS 反相器

数字电路用两种电压分别表示 0 和 1，低电压是 0，高电压是 1。构成电路的基本元件是金属氧化物半导体场效应晶体管（MOSFET，下文简称晶体管）。晶体管有三个端子，其中栅极（gate）上的电压控制另外两个端子之间是否导通。对数字电路来说，可以把它看成一个由栅极控制的开关，不必关心它的模拟特性。

晶体管有两种。nMOS 在栅极为 1 时导通，为 0 时断开；pMOS 恰好相反，在栅极为 0 时导通，为 1 时断开。

![晶体管的开关模型。nMOS 在栅极为 1 时导通，pMOS 在栅极为 0 时导通。导通的开关画成蓝色。](fig/switch.svg){width=55%}

为什么要两种？因为 nMOS 传递低电压时几乎没有损失，传递高电压时电压会下降；pMOS 则相反。一个门的输出要能干净地拉到高电压和低电压，所以高的一边用 pMOS 接电源，低的一边用 nMOS 接地。这样组成的电路叫作互补金属氧化物半导体（complementary MOS，CMOS）电路，它是今天几乎所有数字芯片采用的工艺。

最简单的 CMOS 电路是反相器（inverter），也叫非门。它只有一个 pMOS 和一个 nMOS：pMOS 接在电源 Vdd 和输出 Y 之间，叫作上拉网络（pull-up network）；nMOS 接在输出 Y 和地 GND 之间，叫作下拉网络（pull-down network）；两个晶体管的栅极都接输入 A。

![CMOS 反相器。输入 A 为 0 时 pMOS 导通，输出被拉到电源，是 1；A 为 1 时 nMOS 导通，输出被拉到地，是 0。](fig/cmos-inv.svg){width=45%}

A 为 0 时，pMOS 导通而 nMOS 断开，输出和电源相连，Y 为 1；A 为 1 时反过来，Y 为 0。无论输入是什么，两个网络总是恰有一个导通，所以电源和地之间永远没有一条稳定的通路。这是 CMOS 省电的原因：电路只在输出翻转、给后面的导线充放电的那一刻消耗能量，保持不变时几乎不耗电。

下面用代码把这个模型写下来。一个开关网络用嵌套的元组表示：`("n", "A")` 是栅极接信号 A 的 nMOS，`("p", "A")` 是 pMOS，`("series", x, y)` 和 `("parallel", x, y)` 是把两个子网络串联或并联。`conducts` 判断网络两端是否导通，`gate_output` 检查上拉和下拉网络恰有一个导通，并据此给出输出：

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

INV_UP, INV_DOWN = ("p", "A"), ("n", "A")      # 反相器：一个 pMOS，一个 nMOS
```

反相器的两个网络各只有一个开关，上面最后一行就是全部的定义。这个模型是理想的，晶体管没有电阻和电容，所以看不出电路有多快，这个问题留到本小节最后讲。

## 与非门和或非门

在反相器里再加一个输入 B。让两个 nMOS 串联：只有 A 和 B 都为 1，下拉网络才导通，输出才为 0，这正是与非门（NAND）。此时上拉网络需要在 A 或 B 任一个为 0 时导通，所以两个 pMOS 并联。把串联换成并联，就得到或非门（NOR）：两个 nMOS 并联，两个 pMOS 串联，只要 A 或 B 有一个为 1，输出就是 0。

![CMOS 与非门。新加的是输入 B 一侧的晶体管，上拉网络是两个并联的 pMOS，下拉网络是两个串联的 nMOS。](fig/cmos-nand.svg){width=40%}

![CMOS 或非门。上拉网络是两个串联的 pMOS，下拉网络是两个并联的 nMOS。](fig/cmos-nor.svg){width=40%}

观察这两张图可以发现，上拉网络总是下拉网络的对偶（dual）：把串联换成并联、并联换成串联，再把 nMOS 换成 pMOS。这个规律保证了对任何输入，上拉和下拉网络恰有一个导通，输出既不会悬空也不会短路。所以描述一个 CMOS 门，只需要给出下拉网络。代码里 `dual` 完成对偶变换，`cmos_gate` 由下拉网络得到整个门：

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

NAND = ("series", ("n", "A"), ("n", "B"))      # 两个 nMOS 串联：A、B 都为 1 时输出为 0
NOR  = ("parallel", ("n", "A"), ("n", "B"))    # 两个 nMOS 并联：A、B 有一个为 1 时输出为 0
```

与非门和或非门都用 4 个晶体管，`test.py` 检查了这一点，也检查了这两个开关级的门对所有输入的输出与真值表一致。

为什么基本的门是“与非”和“或非”，而不是“与”和“或”？因为一级 CMOS 电路天然是反相的：输入变高，nMOS 导通，输出被拉低。要得到与门，必须在与非门后面再接一个反相器，一共 6 个晶体管，比与非门多一半。另外，串联的晶体管越多，电阻越大，门越慢，所以实际的门电路一般最多有 4 个输入。

## 门级电路模拟器

开关级的描述太细了。一个 32 位加法器有上千个门，而我们关心的是它们怎样连接，不是每个门里面怎样排晶体管。所以从这里开始，把一个门当成黑盒：它有若干个输入线和一根输出线，输出由输入按门的类型决定。与非门的输出是“所有输入都为 1”的反，或非门的输出是“所有输入都为 0”的反。

由门和线连成的电路用网表（netlist）表示。网表是一张列表，每个条目是一个门：它的类型、它的输入接到哪些线上，以及它的输出线的名字。输入线是电路的输入，每个门的输出线以门的编号命名，叫 `g0`、`g1` 等。下图是一个例子，右边是模拟器保存它的方式：

![一个两门电路和它的网表。网表是一张字典，键是门的输出线，值是门的类型和输入线的列表。](fig/netlist-net.svg){width=50%}

`Circuit` 类保存网表。`gate` 加入一个门，只允许它连到已经存在的线上，所以电路里不会有环，字典的插入顺序也正好是从输入到输出的顺序。门的类型目前有两种，与非门和或非门，它们的函数写在 `GATES` 里。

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
        self.inputs = list(inputs)    # 输入线的名字
        self.gates = {}               # 网表：输出线名 -> (门的类型, 输入线名的列表)
        self.outputs = []             # 哪些线是整个电路的输出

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

求值时只需要按插入的顺序遍历一次，每个门用已经算好的输入线算出自己的输出线。`truth_table` 穷举全部输入组合，得到真值表（truth table），第一个输入作为最高位。`check` 把电路和一个 Python 写的规格函数逐行比较，是以后每个电路的测试方法。

![同一个电路的真值表。第一个输入是最高位，行号就是 a、b、c 三位表示的数。](fig/netlist-table.svg){width=36%}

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

门的输入端数不限，这是一个简化，前面说过真实的门最多只有 4 个输入左右，后面讲延迟时还会回到这个问题。下面是与非门的真值表：

```python
# 与非门的真值表
c = Circuit("a", "b")
c.outputs.append(c.nand("a", "b"))
for bits, outs in c.truth_table():
    print(bits, outs)
```

```text
(0, 0) (1,)
(0, 1) (1,)
(1, 0) (1,)
(1, 1) (0,)
```

模拟器不允许电路里有环。含有环的电路是有记忆的，那是“时序逻辑与状态机”小节的内容，到那时再放宽这个限制。

## 用与非门搭出所有的门

有了与非门，其他的门都可以搭出来。把与非门的两个输入接在一起，得到的是非门，因为 a 与 a 就是 a。在与非门后面接一个非门，得到与门。或门要用到德摩根定律（De Morgan’s laws）：a 或 b 等于“非（非 a 与 非 b）”。所以先把两个输入各自取反，再送进与非门，就是或门。

![用与非门搭出非门、与门和或门。](fig/nandgates.svg){width=70%}

下面的函数在电路 `c` 里加入若干个门，并返回结果那根线的名字。这里把输入端数不限的性质利用起来，`and_` 和 `or_` 可以有任意多个输入。最后一个函数是异或门，它需要 4 个与非门，思路是先算 a 和 b 的与非，再让这个结果分别与 a、b 做一次与非，最后把这两个结果再做一次与非：

```python
# 只用与非门搭出其他逻辑。每个函数在电路 c 里加入若干个门，
# 并返回结果那根线的名字。

def not_(c, a):
    return c.nand(a, a)               # 两个输入接在一起

def and_(c, *ins):
    return not_(c, c.nand(*ins))      # 与非之后再取反

def or_(c, *ins):
    return c.nand(*[not_(c, a) for a in ins])    # 德摩根定律：a 或 b 等于 非（非a 与 非b）

def xor_(c, a, b):
    n = c.nand(a, b)
    return c.nand(c.nand(a, n), c.nand(b, n))    # 异或，四个与非门
```

```python
c = Circuit("a", "b")
c.outputs.append(xor_(c, "a", "b"))
check(c, lambda a, b: (a ^ b,))
print("异或门用了", c.size(), "个与非门")
```

```text
异或门用了 4 个与非门
```

或非门同样是通用的，用它也能搭出所有的门，方法和上面对称。后面讲到锁存器时会看到，或非门更方便。

## 从真值表到电路

现在可以回答一个更一般的问题：任意一个真值表，能不能搭出对应的电路？答案是肯定的，而且方法很机械。

对真值表里每个输出为 1 的行，写一个乘积项，它只在输入恰好等于这一行时为 1。例如，三个输入 a、b、c 的真值表里，a 为 0、b 为 1、c 为 1 的那一行对应乘积项“非 a 与 b 与 c”。把所有这样的项相或，就得到一个积之和（sum of products）形式的表达式，它在输出为 1 的行上为 1，在其余行上为 0。这样的乘积项叫作最小项（minterm），因为它包含了全部的输入变量。

这个构造用到的门只有三种：对输入取反的非门，实现乘积项的与门，以及汇总所有项的或门。如果把与门和或门各自展开成与非门，会发现与门末尾的非门和或门开头的非门成对出现，抵消之后，每个乘积项就是一个与非门，汇总也是一个与非门。所以积之和电路最终是两级与非门，前面再加上必要的非门。

代码里，一个乘积项用字符串表示，第 i 个字符对应第 i 个输入。字符 `"1"` 表示该输入以原变量出现，`"0"` 表示以反变量出现，`"-"` 表示不出现。例如 `"01-"` 表示“非 a 与 b”，与 c 无关。真值表用一个列表表示，第 i 项是输入组合 i 对应的输出，组合的编号把第一个输入当作最高位。`minterms` 从真值表中取出所有最小项，`build_sop` 把一组乘积项实现为两级与非门：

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
    inverted = {}                         # 每个输入的反相只需做一次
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

用它实现多数表决函数，三个输入中至少有两个为 1 时输出 1。它也恰好是全加器的进位输出，下一个小节会用到。真值表中输出为 1 的是第 3、5、6、7 行，所以有四个最小项，电路共有 3 个非门、4 个三输入与非门、1 个四输入与非门，一共 8 个门：

![多数表决函数的真值表和积之和电路。每个与非门对应一个最小项，竖线是输入线及其反相。](fig/sop-raw.svg){width=80%}

```python
MAJ = [0, 0, 0, 1, 0, 1, 1, 1]
raw = from_table("abc", MAJ)
small = from_table_simplified("abc", MAJ)
print("化简前", raw.size(), "个门，化简后", small.size(), "个门")
```

```text
化简前 8 个门，化简后 4 个门
```

第二个数字是下一节的结果。这个构造证明了与非门是通用的，任何组合逻辑函数都可以只用它来实现。但是它用的门并不少。例如奇偶校验函数有 2 的 n−1 次方个最小项，而且彼此无法合并，对 32 位的输入完全不可行。好在实际用到的函数通常有很多重复的结构，可以化简。

## 逻辑化简

看多数表决函数的最小项“非 a 与 b 与 c”和“a 与 b 与 c”。它们只有 a 不同，相或之后可以提取公因子：（非 a 或 a）与 b 与 c，而非 a 或 a 恒为 1，所以结果就是“b 与 c”。这条规律可以叙述为，两个乘积项只有一个变量互为反变量、其余完全相同时，可以合并成一项，并去掉这个变量。每合并一次，乘积项少一个文字，门的输入端也少一个。

反复应用这条规律，最后留下来的、不能再合并的项叫作质蕴涵项（prime implicant）。人工做这件事可以借助卡诺图（Karnaugh map）。卡诺图把真值表排成二维的格子，使得相邻的两格恰好只有一个变量不同，这样可以合并的项在图上正好是相邻的格子。要做到这一点，格子的排列不能按二进制顺序，而要按格雷码（Gray code）：00、01、11、10，相邻的两个编码只差一位，首尾两个也只差一位，所以卡诺图的上下边缘、左右边缘是连起来的。

![多数表决函数的卡诺图。把值为 1 的相邻格子圈起来，每个圈对应一个乘积项：圈内变化的变量被消去，不变的变量保留。蓝色的圈是这一步新加的。](fig/kmap-maj.svg){width=45%}

圈的大小必须是 2 的幂，圈得越大，消去的变量越多。上图中，实线圈住 a 为 1 且 b 为 1 的两格，对应乘积项 a 与 b，c 在圈内变化所以被消去；虚线圈对应 a 与 c；点线圈对应 b 与 c。三个圈把全部四个 1 盖住，函数就是这三个项之和。圈可以重叠，也可以绕过边界。下面的四变量例子有三个圈，其中实线圈由上下两个边缘连成，虚线圈由四个角连成。

![四个变量的例子。圈绕过了图的边缘，同一种线型的几块是同一个圈。](fig/kmap-four.svg){width=42%}

卡诺图只适合四五个变量以下，更多变量要靠程序。上面手工做的事情，可以写成两步算法，叫作奎因-麦克拉斯基算法（Quine–McCluskey algorithm）。第一步，反复合并所有只有一位不同的项，直到不能合并，得到全部质蕴涵项；第二步，选出一组质蕴涵项把所有最小项盖住。代码里 `merge` 合并两个项，`prime_implicants` 求出全部质蕴涵项：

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

选择质蕴涵项时，有些最小项只被一个质蕴涵项盖住，这个质蕴涵项必不可少，先选出来；剩下的最小项用贪心的办法，每次选盖住最多的。这样得到的并不一定是项数最少的覆盖，求最优解是一个 NP 难的问题，工业界的 Espresso 等工具使用更精细的启发式方法，但对本小节的规模已经足够。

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
    for m in minterm_list:                # 只被一个质蕴涵项盖住的最小项，迫使我们选它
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

化简后的多数表决函数只剩三个乘积项，每个项也只有两个文字，也不需要任何非门：

![化简后的多数表决电路，共 4 个门。](fig/sop-min.svg){width=45%}

前面 `demo.py` 的输出已经给出：8 个门化简成了 4 个。`test.py` 还检查了其他情形：上面卡诺图里四变量的例子从 12 个门化简成 8 个；对三个输入的全部 256 个函数，化简后的电路与化简前的真值表相同，且门数不会更多。

化简还有一种常见的情形没有讲到，就是某些输入组合永远不会出现，对应的输出可以任意取值，这叫作无关项（don’t care）。把它们当作 0 或 1 都可以，选择有利于合并的取法，电路可以更小。这里不展开。

## 多路选择器

下面用前面的工具搭出处理器里最常用的部件。多路选择器（multiplexer，简称 mux）按一个选择信号，从若干个输入中选一个送到输出。最简单的是二选一：选择信号 s 为 0 时输出 a，为 1 时输出 b。

写成表达式，输出是“a 与 非 s”和“b 与 s”的和，也就是 s 取 0 时 a 通过，取 1 时 b 通过。这是积之和的形式，用两级与非门实现，只需要多一个非门产生“非 s”，共 4 个门：

![门级的二选一选择器，共 4 个门。](fig/mux-mux.svg){width=50%}

处理器里的选择器是对一整个字操作的，32 位的选择器有 32 位 a 和 32 位 b，共用同一个选择信号。所以非 s 只需要算一次，每一位再各用 3 个与非门。代码里 `mux2_bus` 处理一组等宽的线，`mux2` 是它的单比特版本：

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

这就是 3.2.1 的数据通路里反复出现的 BSel、WBSel、PCSel：它们都是选择器，由控制逻辑给出选择信号。`test.py` 检查了 `mux2` 的真值表，并检查了用前面的方法从真值表自动生成、再化简得到的选择器与手工搭的功能相同。三选一、四选一的选择器可以用二选一叠起来：先在两对输入里各选一个，再从两个结果里选一个。

## 译码器

译码器（decoder）把一个 n 位的编号变成 2 的 n 次方根线，编号为 i 时，只有第 i 根线为 1。译码器的作用是“按地址选中一个东西”。寄存器堆的写口需要它：寄存器编号 rd 经过译码器，只有被选中的那个寄存器收到写使能。控制逻辑也需要它：把 `opcode` 译成“这是 add”“这是 lw”等一组信号，就是对指令编码的译码。

输出 i 为 1，当且仅当编号的每一位都与 i 的对应位相同。用或非门实现很方便：或非门在全部输入都是 0 时输出 1，所以让第 i 个或非门接收“与 i 不符时会变成 1”的那些线，也就是 i 的某一位为 0 时接这一位本身，为 1 时接这一位的反相。二到四译码器需要 2 个非门和 4 个或非门：

![二到四译码器。每个或非门的输出对应一种编号。](fig/decoder.svg){width=38%}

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

## 相等比较器

比较器（comparator）判断两个 n 位的数是否相等。每一位相同，当且仅当这两位的异或为 0，所以对每一位做一次异或，再把所有结果送进一个或非门：只要有一位不同，或非门的输出就是 0。3.2.1 里 `beq` 指令需要判断两个寄存器是否相等，就是这个部件。两位的比较器用 2 个异或（共 8 个与非门）和 1 个或非门，一共 9 个门：

![两位相等比较器。上下两个单元是用四个与非门搭成的异或门。](fig/equal.svg){width=62%}

```python
def equal(c, xs, ys):
    """相等比较器：对应位全部相同时输出 1。"""
    return c.nor(*[xor_(c, x, y) for x, y in zip(xs, ys)])
```

32 位的比较器要 32 个异或门和一个 32 输入的或非门。前面说过，真实的门没有这么多输入，所以实际中会用多级的或非和与非门分层汇总，这会增加几级门的延迟。

```python
mux = Circuit("s", "a", "b")
mux.outputs.append(mux2(mux, "s", "a", "b"))
dec = Circuit("s1", "s0")
dec.outputs += decoder(dec, dec.inputs)
eq = Circuit("a1", "a0", "b1", "b0")
eq.outputs.append(equal(eq, eq.inputs[:2], eq.inputs[2:]))
for name, c in (("选择器", mux), ("译码器", dec), ("比较器", eq)):
    print(name, c.size(), "个门，最长路径", depth(c), "级")
```

```text
选择器 4 个门，最长路径 3 级
译码器 6 个门，最长路径 2 级
比较器 9 个门，最长路径 4 级
```

这些数字里的“最长路径”就是下一节讲的内容。

## 组合电路的延迟

电路算出结果需要时间，因为信号要依次通过一级一级的门，每个门的输出需要一小段时间才会稳定。最简单的模型是假设每个门的延迟都是一个单位，那么一根线的延迟就是从输入出发、到这根线为止经过的最多的门数，叫作这根线的逻辑级数。整个电路里最长的那条路径叫作关键路径（critical path），它的级数决定电路多久才能保证输出稳定：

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

利用网表的构造顺序，`levels` 一次遍历就能算出所有线的级数。每个门的级数比它最深的输入线多 1。`critical_path` 从输出出发，每次沿着级数最大的输入线往回走。

```python
print(critical_path(mux))
```

```text
['s', 'g0', 'g1', 'g3']
```

二选一选择器的关键路径从 s 出发，先经过产生非 s 的反相器 g0，再经过 g1 和最后的 g3，共 3 级，这和上面的图一致。

![选择器的关键路径用蓝色标出。从 s 到输出要经过 3 个门，而从 a 或 b 到输出只经过 2 个门。](fig/mux-delay.svg){width=50%}

这个数字很重要。组合逻辑的输入来自寄存器，输出又要写回寄存器，所以时钟周期至少要容得下关键路径上的全部延迟。3.2.1 里单周期处理器的周期由最慢的指令 `lw` 决定，原因就是它的关键路径最长。想让处理器更快，要么缩短关键路径，下一个小节“运算电路”会用先行进位加法器缩短加法的关键路径，要么把它切开，这就是流水线。

一个电路不一定每时每刻都有稳定的输出。输入变化之后，各条路径上的信号在不同的时间到达，输出在稳定之前可能出现短暂的错误值，叫作毛刺（glitch）。下面的函数在模拟器里按单位延迟逐步更新所有的线，每一步所有的门同时根据上一步的值算出新值：

```python
def trace(c, old, new, wire, ticks):
    """每个门的延迟都是一个单位。输入在时刻 0 从 old 突变为 new，
    返回线 wire 在时刻 0 到 ticks 的取值。"""
    cur = c.evaluate(old)
    cur.update(new)                       # 输入突变了，门还没来得及反应
    history = [cur[wire]]
    for _ in range(ticks):
        prev, cur = cur, dict(new)
        for out, (kind, ins) in c.gates.items():
            cur[out] = GATES[kind](*[prev[w] for w in ins])
        history.append(cur[wire])
    return history
```

取 a 和 b 都为 1。此时无论 s 是什么，选择器的输出都应该是 1，可是当 s 由 1 变 0 的时候：

```python
before, after = dict(s=1, a=1, b=1), dict(s=0, a=1, b=1)
print(trace(mux, before, after, "g3", 4))
```

```text
[1, 1, 0, 1, 1]
```

输出在第 2 个单位时间短暂地变成了 0。原因是 s 通过两条长度不同的路径到达输出：一条经过反相器，一条直接进入与非门，当 s 变化时，两个与非门的输出有一段时间同时是 1，输出于是变成 0。

![毛刺的产生。s 由 1 变为 0 之后，输出 y 在第 2 个时间单位短暂地变为 0。](fig/glitch.svg){width=60%}

只要输出在稳定之前没有被别人使用，毛刺就是无害的。这正是同步电路的做法：只在时钟沿读取组合逻辑的输出，而时钟沿的间隔留够了关键路径的延迟，让所有的毛刺都已经消失。如果毛刺直接送进了有记忆的元件，比如“时序逻辑与状态机”小节要讲的锁存器，就会被错误地记下来。这也是那一小节要引入时钟的原因。

::: 参见
想亲手搭一遍：Nand2Tetris 的第 1 章从一个与非门出发，在硬件描述语言中逐个搭出非、与、或、异或、多路选择器和译码器，是本小节的另一种做法；伯克利 CS61C 的实验用 Logisim 搭出组合电路。
:::

## 参考来源

- 伯克利 CS61C《Great Ideas in Computer Architecture》：课程笔记 "Synchronous Digital Systems" 中的 "Transistors" 和 "Combinational Logic" 两节
- 苏黎世联邦理工学院《Digital Design and Computer Architecture》：2024 春 Lecture 4 "Combinational Circuits: Theory"、Lecture 5 "Combinational Circuits: Design"、Lecture 10 "Sequential Circuits and Timing" 中关于延迟的部分
- 《The Elements of Computing Systems》（Nand2Tetris）：第 1 章 "Boolean Logic"
- Sarah Harris、David Harris：《Digital Design and Computer Architecture》第 1 章 "From Zero to One" 中的 CMOS 晶体管一节，以及第 2 章 "Combinational Logic Design"
- Neil Weste、David Harris：《CMOS VLSI Design》第 1 章 "Introduction" 与第 2 章 "MOS Transistor Theory" 中关于 CMOS 逻辑门和对偶网络的部分
- 奎因-麦克拉斯基算法：E. J. McCluskey, "Minimization of Boolean Functions", Bell System Technical Journal, 1956；卡诺图：M. Karnaugh, "The Map Method for Synthesis of Combinational Logic Circuits", 1953

本小节的图均为本书自绘，源文件在 `fig/` 目录；代码在 `code/` 目录。
