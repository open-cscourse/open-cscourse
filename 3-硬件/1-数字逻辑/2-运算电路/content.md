# 运算电路

上一小节从晶体管开关出发，搭出了与非门、选择器、译码器和相等比较器，还让模拟器算出一个电路最长路径上的门数。那一小节的最后留下了一个问题：组合逻辑的关键路径决定了时钟周期至少要多长，而处理器里最常用的运算是加法，它的关键路径有多长，能不能缩短？本小节回答这个问题，并把 3.2.1 数据通路里的 ALU 方框打开。

演进的线索是这样的。先用门搭出一位的加法器，把它串起来得到 n 位的行波进位加法器；再用补码让同一个加法器做减法；接着发现行波进位加法器太慢，于是换成先行进位加法器，并用模拟器测出两者的逻辑级数；然后加入桶形移位器，把加减法、移位、逻辑运算和比较组合成 ALU；最后讲移位相加的乘法器，并用图和文字说明除法器和浮点运算单元的结构。

代码在 `code/` 目录下，沿用上一小节的门级模拟器：`gates.py`、`compose.py`、`modules.py` 和 `timing.py` 原样复制自上一小节，本小节的每个部件各放在一个新文件里。`test.py` 对小位宽的电路穷举全部输入，对 32 位的电路用大量随机数和边界值测试，每次都与 Python 的整数运算比较；`demo.py` 打印正文里用到的例子。

## 半加器与全加器

二进制加法和十进制的竖式加法一样，从最低位开始逐位相加，每一位最多向高一位送出一个进位。最低位只需要把两个比特相加，结果是 0、1 或 2，用两个比特表示：和（sum）是结果的低位，进位（carry）是结果的高位。做这件事的电路叫半加器（half adder）。和为 1 当且仅当两个输入恰有一个为 1，所以它是两个输入的异或；进位为 1 当且仅当两个输入都为 1，所以它是两个输入的与。

上一小节用 4 个与非门搭出了异或门，它的第一个门算的是 a 与 b 的与非，这正好是进位的反相。所以半加器不必另起炉灶，只要在这个与非门后面接一个反相器就得到进位，一共 5 个门：

![半加器。异或部分是上一小节的四个与非门，第一个与非门的输出再取反就是进位。](fig/adder-half.svg){width=48%}

除了最低位，其余各位都要把三个比特相加：两个操作数的对应位，以及低一位送来的进位。这样的电路叫全加器（full adder）。它可以用两个半加器串起来实现：第一个半加器先算 a 与 b，第二个再把结果与进位输入 cin 相加。两个半加器各可能产生一个进位，但它们不会同时为 1，因为第一个半加器产生进位时它的和一定是 0，第二个半加器就不会再进位。所以全加器的进位输出是这两个进位的或。前面说过，每个半加器里现成的是进位的反相，而“两个信号的或”就是“它们反相的与非”，所以只要再加一个与非门：

![全加器由两个半加器组成，新加的是进位输入 cin 和汇总两个进位的与非门。](fig/adder-full.svg){width=85%}

代码里，`half_adder_n` 返回和以及进位的反相，供全加器共用；`half_adder` 是完整的半加器：

```python
def half_adder_n(c, a, b):
    """半加器，返回和 s 以及进位的反相 nc。
    nand(a, b) 正好是进位的反相，异或的第一个门
    也要用它，所以两者共用。"""
    nc = c.nand(a, b)
    s = c.nand(c.nand(a, nc), c.nand(b, nc))
    return s, nc

def half_adder(c, a, b):
    """半加器，返回和 s 与进位，共 5 个与非门。"""
    s, nc = half_adder_n(c, a, b)
    return s, not_(c, nc)

def full_adder(c, a, b, cin):
    """全加器由两个半加器串成。两个进位至多有一个为 1，
    所以 cout 是它们的或，也就是它们反相的与非。"""
    s1, n1 = half_adder_n(c, a, b)
    s, n2 = half_adder_n(c, s1, cin)
    return s, c.nand(n1, n2)
```

全加器的进位输出在三个输入中至少有两个为 1 时为 1，这就是上一小节化简过的多数表决函数。那里化简后的电路也用 4 个门，这里的 9 个门同时还算出了和。穷举 8 种输入，电路与竖式加法一致：

```python
# 全加器的真值表
c = Circuit("a", "b", "cin")
c.outputs += full_adder(c, "a", "b", "cin")
for (a, b, cin), (s, cout) in c.truth_table():
    print(f"{a} + {b} + {cin} = 进位 {cout}，和 {s}")
print("全加器用了", c.size(), "个门")
```

```text
0 + 0 + 0 = 进位 0，和 0
0 + 1 + 1 = 进位 1，和 0
1 + 1 + 1 = 进位 1，和 1
全加器用了 9 个门
```

上面只列出了 8 行中的 3 行，`test.py` 穷举检查了全部 8 行，也检查了这 9 个门的网表与图中画的完全一致。

## 行波进位加法器

一个 n 位的数在电路里是 n 根线。本小节约定，一组线用 Python 的列表表示，下标 0 是最低位，这和竖式加法从右往左算的顺序一致。`to_bits` 把整数拆成这样的比特列表，`from_bits` 把它拼回来，测试时用它们在电路和 Python 整数之间转换：

```python
# 本小节的数都用一组线表示，下标 0 的线是最低位。
# 上一小节的译码器把下标 0 当作最高位，那是编号的写法；
# 做算术时让低位在前更自然。

def to_bits(x, n):
    """把整数 x 取模 2 的 n 次方，写成 n 个比特，最低位在前。"""
    return [(x >> i) & 1 for i in range(n)]

def from_bits(bits):
    """to_bits 的逆运算，把比特当作无符号数。"""
    return sum(b << i for i, b in enumerate(bits))
```

把 n 个全加器排成一行，第 i 位的进位输出接到第 i+1 位的进位输入，就得到 n 位的加法器。最低位的进位输入 c0 平时接 0，后面做减法时会用到它；最高位的进位输出 cn 表示结果放不进 n 位。进位像波浪一样从最低位一位一位地传到最高位，所以这种加法器叫行波进位加法器（ripple-carry adder）。

![四位行波进位加法器。新加的是把四个全加器首尾相接的进位线。](fig/ripple.svg){width=80%}

`ripple_adder` 和上一小节的 `mux2_bus` 一样，接收线的列表，在电路里加入门，返回输出线的列表。它同时返回全部进位线，因为后面判断溢出要用到最高两位的进位。`adder_circuit` 生成一个完整的 n 位加法器电路，`add` 用这个电路算一次加法：

```python
def ripple_adder(c, xs, ys, cin):
    """行波进位加法器。xs、ys 是等宽的线列表，最低位在前。
    返回和的线列表与进位的线列表：carries[i] 是进入
    第 i 位的进位，carries[n] 是最高位向外的进位。"""
    carries = [cin]
    sums = []
    for x, y in zip(xs, ys):
        s, cout = full_adder(c, x, y, carries[-1])
        sums.append(s)
        carries.append(cout)
    return sums, carries

def adder_circuit(n, adder=ripple_adder):
    """生成 n 位加法器的电路。输入依次是 a0..a(n-1)、
    b0..b(n-1) 和 cin，输出是 n 个和位与最后的进位。"""
    c = Circuit(*[f"a{i}" for i in range(n)],
                *[f"b{i}" for i in range(n)], "cin")
    sums, carries = adder(c, c.inputs[:n], c.inputs[n:2 * n], "cin")
    c.outputs += sums + [carries[n]]
    return c

def add(c, n, a, b, cin=0):
    """用电路 c 计算两个 n 位无符号数之和，返回 (和, 进位)。"""
    out = c(*to_bits(a, n), *to_bits(b, n), cin)
    return from_bits(out[:n]), out[n]
```

四位的加法器算 11 加 6，结果 17 放不进四位，于是和是 17 减 16 得到的 1，进位是 1：

```python
# 四位行波进位加法器：11 加 6，以及位宽增大时的门数和最长路径
adder4 = adder_circuit(4)
print("11 + 6 =", add(adder4, 4, 11, 6))
for n in (4, 8, 16, 32):
    c = adder_circuit(n)
    print(f"{n} 位行波进位加法器：{c.size()} 个门，最长路径 {depth(c)} 级")
print("关键路径从", critical_path(c)[0], "出发")
```

```text
11 + 6 = (1, 1)
4 位行波进位加法器：36 个门，最长路径 12 级
8 位行波进位加法器：72 个门，最长路径 20 级
16 位行波进位加法器：144 个门，最长路径 36 级
32 位行波进位加法器：288 个门，最长路径 68 级
关键路径从 a0 出发
```

门数是每位 9 个，随位宽线性增长，这没有问题。问题在最长路径：位宽每增加一位，最长路径就多 2 级。原因从全加器的图上可以看出，进位输入 cin 要经过第二个半加器的第一个与非门和最后汇总进位的与非门，才能变成进位输出，而高位的进位必须等低位的进位算出来。32 位的加法器，最长路径是从 a0 出发、穿过全部 32 个进位的 68 级，比 32 位的选择器或比较器慢一个数量级。加法几乎出现在每一条指令里，这样的加法器会拖慢整个处理器。不过在解决速度问题之前，先让它学会减法。

## 补码与减法器

到目前为止，n 位的比特串都当作无符号数，表示 0 到 2 的 n 次方减 1。要表示负数，计算机普遍采用补码（two’s complement）：n 位的比特串，最高位的权重不是 2 的 n−1 次方，而是负的 2 的 n−1 次方，其余各位不变。例如四位的 1011，按无符号数是 8+2+1，等于 11；按补码是 −8+2+1，等于 −5。补码能表示 −2 的 n−1 次方到 2 的 n−1 次方减 1，最高位为 1 的都是负数，所以最高位也叫符号位。最高位为 1 的比特串，按补码读出的值恰好比按无符号数读出的值小 2 的 n 次方，`signed` 就是这样做的：

```python
def signed(x, n):
    """把 n 位的无符号数 x 按补码解释，返回有符号整数。"""
    return x - (1 << n) if x >> (n - 1) else x
```

```python
# 补码
print("-5 的四位补码，从高位到低位是", to_bits(-5, 4)[::-1])
print("四位的 1011 按补码解释是", signed(0b1011, 4))
```

```text
-5 的四位补码，从高位到低位是 [1, 0, 1, 1]
四位的 1011 按补码解释是 -5
```

补码的好处在于，加法电路不需要知道操作数是有符号还是无符号的。n 位的加法器实际算的是模 2 的 n 次方的加法，而同一个比特串的两种解释恰好相差 2 的 n 次方的整数倍，所以无论把输入当作哪一种数，输出按同样的方式解释都是对的。上面的 `to_bits(-5, 4)` 也是这个道理：−5 与 11 模 16 同余，所以 −5 的四位补码就是 11 的二进制。

减法因此可以变成加法。一个数 y 和它按位取反的结果相加，每一位都是 1，也就是 −1，所以 −y 等于 y 按位取反再加 1。于是 x − y 等于 x 加上 y 按位取反、再加 1。取反用异或门：一个比特与 1 异或就是取反，与 0 异或不变。“再加 1”则正好用上最低位的进位输入。加一根控制线 sub，接到每一位 y 的异或门上，同时接到进位输入 c0，sub 为 0 时电路做加法，为 1 时做减法：

![加减法器。新加的是 b 的每一位上的异或门，以及同时接到异或门和进位输入的控制线 sub。](fig/addsub.svg){width=75%}

处理器做完加减法，还常常需要知道结果的几个性质，它们叫标志位（flag）。Z 表示结果为零；N 表示结果为负，它就是结果的最高位；C 是最高位向外的进位。V 表示有符号溢出（overflow），也就是精确的结果放不进 n 位补码。溢出只发生在两个符号相同的数相加的时候，这时结果的符号与操作数的不同。用进位来判断更简单：溢出当且仅当进入最高位的进位与从最高位出去的进位不相等。这就是 `ripple_adder` 要返回全部进位线的原因：

```python
from compose import xor_
from adder import ripple_adder

def addsub(c, xs, ys, sub, adder=ripple_adder):
    """加减法器，sub 为 0 时算 x + y，为 1 时算 x - y。
    x - y 等于 x 加上 y 按位取反再加 1。y 的每一位与 sub
    异或，在 sub 为 1 时取反；sub 同时接到进位输入，
    补上那个 1。返回值的形式与 adder 相同。"""
    return adder(c, xs, [xor_(c, y, sub) for y in ys], sub)

def flags(c, sums, carries):
    """返回四个标志位：结果为零 Z、结果为负 N、
    有符号溢出 V 和进位 C。两个符号相同的数相加、
    结果符号却不同时发生溢出，这时进入最高位的进位
    与从最高位出去的进位不相等。"""
    n = len(sums)
    z = c.nor(*sums)
    v = xor_(c, carries[n - 1], carries[n])
    return z, sums[n - 1], v, carries[n]
```

减法时的进位 C 也有意义：x − y 是 x 加上 2 的 n 次方减 y，当且仅当 x 不小于 y 时，这个和达到 2 的 n 次方，产生进位。所以减法的进位为 1，表示把两个数当作无符号数时没有发生借位。下面是三个四位的例子：

```python
# 四位加减法器，输出和与四个标志位 Z、N、V、C
c = Circuit(*[f"a{i}" for i in range(4)], *[f"b{i}" for i in range(4)], "sub")
sums, carries = addsub(c, c.inputs[:4], c.inputs[4:8], "sub")
c.outputs += sums + list(flags(c, sums, carries))
for a, b, sub in ((3, 5, 1), (7, 1, 0), (5, 3, 1)):
    out = c(*to_bits(a, 4), *to_bits(b, 4), sub)
    r = from_bits(out[:4])
    print(f"{a} {'-' if sub else '+'} {b}：结果 {r}，补码 {signed(r, 4)}，ZNVC {out[4:]}")
```

```text
3 - 5：结果 14，补码 -2，ZNVC (0, 1, 0, 0)
7 + 1：结果 8，补码 -8，ZNVC (0, 1, 1, 0)
5 - 3：结果 2，补码 2，ZNVC (0, 0, 0, 1)
```

3 减 5 得到的比特串按补码读是 −2，没有进位，说明作为无符号数 3 小于 5。7 加 1 在四位补码里放不下，结果变成了 −8，V 为 1。`test.py` 对四位的加减法器穷举了全部 512 种输入，对 32 位的用随机数和边界值，检查了结果和四个标志位。

## 先行进位

回到速度问题。行波进位加法器慢，是因为第 i 位要等第 i−1 位的进位。但是进位并不是只有算出来才能知道的：第 i 位会不会送出进位，只取决于这一位的两个输入和进位输入。

两个输入都为 1 时，无论进位输入是什么，这一位都会送出进位，叫作生成（generate），记 $g_i$ 等于 $a_i$ 与 $b_i$。两个输入恰有一个为 1 时，这一位会把进位输入原样送出去，叫作传播（propagate），记 $p_i$ 等于 $a_i$ 异或 $b_i$。两个输入都为 0 时，进位到这一位就停止了。所以第 i+1 位的进位输入是“$g_i$，或者 $p_i$ 与第 i 位的进位输入”。把这个式子展开，例如进入第 3 位的进位 $c_3$ 是这样的：

$$c_3 = g_2 + p_2 g_1 + p_2 p_1 g_0 + p_2 p_1 p_0 c_0$$

式中的加号表示或，相邻的字母表示与。它的意思很直观：进位能送到第 3 位，要么是第 2 位自己生成的，要么是第 1 位生成、第 2 位传播过来的，依此类推，最后一项是 c0 一路穿过第 0 到 2 位。每个乘积项是一个与非门，汇总是一个与非门，和上一小节的积之和一样只有两级。所有的 g 和 p 都可以同时算出来，所以每个进位都只比 g、p 晚两级，不再需要等待低位。

![四位先行进位加法器。每一位算出 g 和 p 送给先行进位单元，先行进位单元一次求出全部进位，再送回各位算出和。新加的是先行进位单元和它的连线。](fig/lookahead-cell.svg){width=85%}

这种加法器叫先行进位加法器（carry-lookahead adder）。`carry` 按上面的式子构造一组位的进位输出，`carry_unit` 对每个前缀调用它，求出全部进位。`carry` 在 cin 为 None 时省去最后一项，后面分组时要用到它：

```python
from compose import and_, xor_

def carry(c, gs, ps, cin):
    """一组位的进位输出。gs、ps 是各位的生成信号和传播
    信号，最低位在前。第 j 位生成进位、其上各位全部传播，
    进位就会送出去，对每个 j 取或；cin 不为 None 时，
    再或上 cin 穿过全部各位的那一项。每一项是一个
    与非门，再用一个与非门汇总，所以只有两级。"""
    k = len(gs)
    terms = [[gs[j]] + ps[j + 1:k] for j in range(k)]
    if cin is not None:
        terms.append(ps + [cin])
    return c.nand(*[c.nand(*t) for t in terms])

def carry_unit(c, gs, ps, cin):
    """先行进位单元，一次求出进入第 1、2……位直到最高位
    向外的全部进位。每个进位都由 carry 直接算出。"""
    return [carry(c, gs[:k], ps[:k], cin)
            for k in range(1, len(gs) + 1)]
```

`test.py` 穷举了四位先行进位单元的全部 512 种输入，检查它与逐位递推“$g_i$，或者 $p_i$ 与进位”的结果相同，并且只有 2 级。

代价也很明显。第 k 个进位有 k+1 项，最长的一项有 k+1 个输入，门数随位数平方增长，门的输入端数也随位数增长。上一小节说过，真实的门最多只有 4 个输入左右，所以一个先行进位单元一般只管 4 位。

## 分组先行进位

32 位怎么办？办法是分组，再把同样的思想用一次。把 32 位分成 8 组，每组 4 位。从组外看，一组也只是一个会送出或者传送进位的“大的位”：组内自己能生成进位，记作组生成信号 G，它就是 `carry` 在没有 cin 时的结果；进位输入能穿过整组，当且仅当组内每一位都传播，记作组传播信号 P，它是组内各位 p 的与。有了每组的 G 和 P，就可以用同样的先行进位单元，一次求出进入每一组的进位。8 组仍然比 4 多，就再分一次组，直到只剩不超过 4 个。

![32 位的分组先行进位。第 i 组是位 4i 至 4i+3 的四位加法器，它向上送出组生成信号 G 和组传播信号 P（图中只标了 G）。先行进位单元逐级向上汇总，再把进位逐级送回。](fig/lookahead-tree.svg){width=85%}

信号先向上走：各位的 g、p 汇总成每组的 G、P，再汇总成更大一组的 G、P。到了顶层，进位开始向下走：顶层求出进入每个大组的进位，大组再求出进入每个小组的进位，小组最后求出组内每一位的进位。`lookahead_carries` 用递归写出这个过程，`lookahead_adder` 与 `ripple_adder` 的接口完全相同，可以互相替换：

```python
def lookahead_carries(c, gs, ps, cin, width=4):
    """分组的先行进位。每 width 位为一组，先求出各组的
    生成信号和传播信号，再把各组当作“位”递归地求出
    进入每一组的进位，组内的进位由各组自己求出。
    返回 [cin, 进入第 1 位的进位, ……, 最高位向外的进位]。"""
    n = len(gs)
    if n <= width:
        return [cin] + carry_unit(c, gs, ps, cin)
    spans = [(lo, min(lo + width, n)) for lo in range(0, n, width)]
    gg = [carry(c, gs[lo:hi], ps[lo:hi], None) for lo, hi in spans]
    gp = [and_(c, *ps[lo:hi]) for lo, hi in spans]
    into = lookahead_carries(c, gg, gp, cin, width)
    carries = [cin]
    for g, (lo, hi) in enumerate(spans):
        inner = carry_unit(c, gs[lo:hi - 1], ps[lo:hi - 1], into[g])
        carries += inner + [into[g + 1]]
    return carries

def lookahead_adder(c, xs, ys, cin, width=4):
    """先行进位加法器，接口与 ripple_adder 相同。先算出
    每一位的生成信号 g 与传播信号 p，再一次求出全部进位，
    最后每一位的和是 p 与进位的异或。"""
    gs = [and_(c, x, y) for x, y in zip(xs, ys)]
    ps = [xor_(c, x, y) for x, y in zip(xs, ys)]
    carries = lookahead_carries(c, gs, ps, cin, width)
    return [xor_(c, p, k) for p, k in zip(ps, carries)], carries
```

`test.py` 对 1 到 6 位穷举，对 8、9、16、32、64 位用随机数和边界值，检查它与 Python 的加法一致；还把两种加法器放进同一个电路接上同样的输入，检查先行进位求出的每一根进位线都与行波进位的相同。

## 两种加法器的延迟对比

现在可以用上一小节的 `depth` 量一量两种加法器了：

```python
# 两种加法器的门数和最长路径
for n in (4, 8, 16, 32, 64):
    r, k = adder_circuit(n), adder_circuit(n, lookahead_adder)
    print(f"{n} 位：行波进位 {depth(r)} 级 {r.size()} 门，"
          f"先行进位 {depth(k)} 级 {k.size()} 门")
```

```text
4 位：行波进位 12 级 36 门，先行进位 8 级 58 门
8 位：行波进位 20 级 72 门，先行进位 12 级 125 门
16 位：行波进位 36 级 144 门，先行进位 12 级 254 门
32 位：行波进位 68 级 288 门，先行进位 16 级 517 门
64 位：行波进位 132 级 576 门，先行进位 16 级 1038 门
```

![两种加法器最长路径上的门数。行波进位随位宽线性增长，分组先行进位随位宽对数增长。](fig/delay.svg){width=70%}

32 位时，行波进位加法器的最长路径是 68 级，分组先行进位只有 16 级，不到前者的四分之一，代价是门数多了不到一倍。16 级是这样来的：算 g 和 p 要 3 级，然后进位树有三层，向上汇总的两层每层 2 级，到顶层后向下的三层每层 2 级，最后和的异或再要 3 级。位宽每扩大到 4 倍，树只多一层，级数只多 4 级，所以 64 位的级数和 32 位相同，因为 32 位的树只有 8 组，顶层还没有用满。

用面积换速度是硬件设计里反复出现的权衡。实际的处理器里有更多加法器的结构，例如把进位的计算看成前缀运算的并行前缀加法器（parallel prefix adder），其中的 Kogge–Stone 加法器的级数也是对数的，但每个节点只合并两组生成和传播信号，门的输入端数固定，结构更规整。它们背后的思想与本节相同：进位不必一位一位地等，生成和传播信号可以组合。

## 桶形移位器

ALU 除了加减法，还要做移位。RISC-V 有三种移位指令：逻辑左移 `sll` 在右边补 0，逻辑右移 `srl` 在左边补 0，算术右移 `sra` 在左边补符号位，使得负数右移一位相当于除以 2 并向下取整。32 位的数可以移 0 到 31 位，移位量取第二个操作数的低 5 位。

最直接的做法是给结果的每一位配一个 32 选 1 的选择器，按移位量从 32 个输入里选一个，这需要很多门。更好的做法是把移位量按二进制拆开：移 13 位等于先移 1 位、再移 4 位、再移 8 位，因为 13 的二进制是 1101。于是电路分成 5 级，第 k 级要么把数据移 2 的 k 次方位，要么原样通过，由移位量的第 k 位控制。每一级的每一位都只是一个二选一选择器，32 位只需要 5 级。这叫桶形移位器（barrel shifter）。

![四位桶形移位器，以右移为例。两级选择器分别由移位量的第 0 位和第 1 位控制，移动 1 位和 2 位；新加的是把选择器连成对数级的连线，左边空出的位接补位 f。](fig/shifter.svg){width=60%}

左移不必再做一套电路。把各位的顺序反过来，左移就变成了右移，移完再反过来即可，这两次反转各是一排二选一选择器，由控制线 left 选择是否反转。补位 f 是控制线 arith 与最高位的与：逻辑移位补 0，算术右移补符号位。

```python
from compose import and_
from modules import mux2_bus

def shift_right_stage(c, xs, amount, s, fill):
    """一级移位。s 为 1 时把 xs 右移 amount 位，左边空出的
    位补 fill；s 为 0 时原样通过。每一位是一个二选一选择器。"""
    n = len(xs)
    moved = [xs[i + amount] if i + amount < n else fill
             for i in range(n)]
    return mux2_bus(c, s, xs, moved)

def barrel_shifter(c, xs, shamt, left, arith):
    """桶形移位器。xs 最低位在前，shamt 是 log2(n) 位的移位量。
    left 为 1 时左移，arith 为 1 时算术右移。移位量的第 k 位
    控制一级“移 2 的 k 次方位”，所以只需要 log2(n) 级。
    左移先把各位的顺序反过来，右移之后再反过来。"""
    fill = and_(c, arith, xs[-1])         # 逻辑移位补 0，算术右移补符号位
    x = mux2_bus(c, left, xs, xs[::-1])
    for k, s in enumerate(shamt):
        x = shift_right_stage(c, x, 1 << k, s, fill)
    return mux2_bus(c, left, x, x[::-1])
```

```python
# 32 位桶形移位器
c = Circuit(*[f"x{i}" for i in range(32)], *[f"s{i}" for i in range(5)], "left", "arith")
c.outputs += barrel_shifter(c, c.inputs[:32], c.inputs[32:37], "left", "arith")
print(f"32 位桶形移位器：{c.size()} 个门，最长路径 {depth(c)} 级")
```

```text
32 位桶形移位器：681 个门，最长路径 15 级
```

`test.py` 对 8 位的移位器穷举了全部数值、移位量和三种移位，对 32 位的用随机数检查了全部 32 种移位量，结果都与 Python 的移位运算一致。

## 组合成 ALU

现在可以搭出 ALU 了。3.2.1 的数据通路里，ALU 是一个方框，那里只用到了加法和减法，选择信号 ALUSel 决定它固定做加法，还是按 `funct7` 做加法或减法。RV32I 的整数运算指令一共需要十种运算：加、减、与、或、异或、三种移位，以及两种小于比较 `slt` 和 `sltu`，它们在第一个操作数小于第二个时给出 1，否则给出 0，前者把操作数当作有符号数，后者当作无符号数。

本小节的 ALU 用一个 4 位的运算码 op 选择运算，取值 0 到 9 依次对应上面十种运算。这个编号是本书自己定的，处理器的控制逻辑会把指令里的 `funct3` 和 `funct7` 翻译成它。ALU 内部的各个部件同时工作，每个部件算出自己的结果，最后由一个选择器按运算码选出一个：

![ALU 的内部结构。加减法器是前面已有的部件，新加的是移位器、逻辑运算、大小比较、结果选择器和译码器。从译码器引出的竖线代表一组控制信号。](fig/alu.svg){width=70%}

运算码先经过上一小节的译码器，变成十根线，恰有一根为 1，叫作独热码（one-hot）。上一小节的译码器把下标 0 当作最高位，所以要把 op 反过来再送进去。由这些线可以直接得到各个部件的控制信号：减、`slt` 和 `sltu` 都要做减法，所以 sub 是这三根线的或。

比较不需要另外的电路，用减法的标志位就可以判断。无符号数 a 小于 b，当且仅当 a 减 b 发生了借位，也就是 C 为 0。有符号数 a 小于 b，当且仅当 a 减 b 的精确结果为负；没有溢出时，这就是 N 为 1，溢出时结果的符号恰好反了过来，所以要看 N 异或 V。

结果选择器用的是积之和：每个候选结果配一根选择线，每一位上把选择线与候选结果相与，再把所有候选相或，因为选择线恰有一根为 1，结果就是被选中的那一个。两级与非门正好实现这个积之和。比较的结果只有最低位有意义，其余位接常数 0。上一小节约定没有输入的与非门输出 0，正好用作常数 0。

```python
from gates import Circuit
from compose import not_, and_, or_, xor_
from modules import mux2, decoder
from addsub import addsub, flags
from lookahead import lookahead_adder
from shifter import barrel_shifter
from bits import to_bits, from_bits

# 运算码 op 是 4 位，下面是它的十种取值
ADD, SUB, AND, OR, XOR, SLL, SRL, SRA, SLT, SLTU = range(10)

def alu(c, a, b, op, adder=lookahead_adder):
    """ALU。a、b 是操作数，op 是运算码，都是最低位在前。
    返回结果的线列表，以及加减法的结果是否为零。
    移位量取 b 的低 log2(n) 位。比较先做减法：有符号数
    看 N 异或 V，无符号数看有没有进位 C。"""
    n = len(a)
    d = decoder(c, op[::-1])              # 独热码：d[i] 为 1 当且仅当 op 等于 i
    sub = or_(c, d[SUB], d[SLT], d[SLTU])
    sums, carries = addsub(c, a, b, sub, adder)
    zero_flag, neg, ovf, carry = flags(c, sums, carries)
    lt = mux2(c, d[SLT], not_(c, carry), xor_(c, neg, ovf))
    shifted = barrel_shifter(c, a, b[:n.bit_length() - 1], d[SLL], d[SRA])
    zero = c.nand()                       # 没有输入的与非门恒为 0
    candidates = [                        # (选择线, 候选结果)
        (or_(c, d[ADD], d[SUB]), sums),
        (d[AND], [and_(c, x, y) for x, y in zip(a, b)]),
        (d[OR],  [or_(c, x, y) for x, y in zip(a, b)]),
        (d[XOR], [xor_(c, x, y) for x, y in zip(a, b)]),
        (or_(c, d[SLL], d[SRL], d[SRA]), shifted),
        (or_(c, d[SLT], d[SLTU]), [lt] + [zero] * (n - 1)),
    ]
    # 积之和：选择线与候选结果相与，再把各个候选相或
    return [c.nand(*[c.nand(s, r[i]) for s, r in candidates])
            for i in range(n)], zero_flag

def alu_circuit(n, adder=lookahead_adder):
    """n 位 ALU 的电路。输入依次是 a、b 和 4 位的 op，
    输出是 n 位结果和零标志位。"""
    c = Circuit(*[f"a{i}" for i in range(n)],
                *[f"b{i}" for i in range(n)],
                *[f"op{i}" for i in range(4)])
    result, z = alu(c, c.inputs[:n], c.inputs[n:2 * n], c.inputs[2 * n:], adder)
    c.outputs += result + [z]
    return c

def run_alu(c, n, a, b, op):
    """用电路 c 计算一次，返回 (结果, 零标志位)。"""
    out = c(*to_bits(a, n), *to_bits(b, n), *to_bits(op, 4))
    return from_bits(out[:n]), out[n]
```

ALU 的默认加法器是先行进位加法器，但也可以换成行波进位的。ALU 还送出加减法结果是否为零的标志位：做减法时，它为 1 当且仅当两个操作数相等，所以许多处理器用这个标志位判断两个寄存器是否相等。3.2.1 的 `beq` 要让 ALU 计算跳转目标，所以另用了一个比较器。

```python
# 32 位 ALU
alu32 = alu_circuit(32)
print(f"32 位 ALU：{alu32.size()} 个门，最长路径 {depth(alu32)} 级")
print("5 - 7 =", signed(run_alu(alu32, 32, 5, 7, SUB)[0], 32))
minus1 = 2 ** 32 - 1                      # -1 的 32 位补码，也是最大的无符号数
print("slt(-1, 1) =", run_alu(alu32, 32, minus1, 1, SLT)[0])
print("sltu(-1, 1) =", run_alu(alu32, 32, minus1, 1, SLTU)[0])
print("-16 算术右移 2 位 =", signed(run_alu(alu32, 32, 2 ** 32 - 16, 2, SRA)[0], 32))
```

```text
32 位 ALU：1887 个门，最长路径 30 级
5 - 7 = -2
slt(-1, 1) = 1
sltu(-1, 1) = 0
-16 算术右移 2 位 = -4
```

同一个比特串全为 1，作为有符号数是 −1，小于 1；作为无符号数是最大的 32 位数，不小于 1。`test.py` 对 4 位的 ALU 穷举了全部操作数和全部十种运算，对 8 位和 32 位的用随机数和边界值测试，结果和零标志位都与 Python 的整数运算一致。

30 级是这个 ALU 最长路径上的门数，比单独的加法器多出的部分，来自运算码的译码、操作数 b 的取反、由标志位得出比较结果，以及最后的选择器。上一小节说过，时钟周期至少要容得下关键路径；对单周期处理器而言，这 30 级只是一条指令的一部分，前面还有取指和读寄存器，后面还有访存和写回。

## 移位相加的乘法器

RISC-V 的 M 扩展加入了乘法和除法指令。二进制乘法与十进制的竖式乘法一样，但更简单，因为乘数的每一位只能是 0 或 1：乘数 b 的第 i 位为 1，就把被乘数 a 左移 i 位加进乘积，为 0 就什么也不加。两个 n 位数的乘积最多有 2n 位。

```python
def shift_add(a, b, n):
    """移位相加。两个 n 位无符号数的乘积有 2n 位。和竖式
    一样，乘数 b 的第 i 位为 1，就把 a 左移 i 位加进乘积。"""
    product = 0
    for i in range(n):
        if (b >> i) & 1:
            product += a << i
    return product
```

```python
# 乘法
print("13 * 11 =", shift_add(13, 11, 4))
```

```text
13 * 11 = 143
```

把这个循环的每一轮展开成一行硬件，就得到阵列乘法器（array multiplier）。第 i 行先让 a 的每一位与 b 的第 i 位相与，得到部分积，这正是“b 的第 i 位为 1 才加 a”；再用一个 n 位的加法器把它加进前面累加的结果。每加完一行，结果的最低位就不会再变，直接成为乘积的一位，其余位右移一位送给下一行，相当于下一个部分积左移了一位。

![四位阵列乘法器。每一行把一个部分积加进累加的结果，新加的是产生部分积的与门和连线，加法器是前面已有的。](fig/mult.svg){width=62%}

```python
def array_multiplier(c, xs, ys):
    """阵列乘法器，把 shift_add 的每一轮展开成一行硬件。
    第 i 行让 xs 的每一位与 ys 的第 i 位相与得到部分积，
    再用 n 位加法器把它加进累加的结果。每加完一行，结果
    的最低位不再变化，成为乘积的一位。返回 2n 位的乘积。"""
    n = len(xs)
    zero = c.nand()
    acc = [and_(c, x, ys[0]) for x in xs]  # 第 0 行只有部分积本身
    product = [acc[0]]
    acc = acc[1:] + [zero]
    for i in range(1, n):
        row = [and_(c, x, ys[i]) for x in xs]
        sums, carries = ripple_adder(c, acc, row, zero)
        product.append(sums[0])
        acc = sums[1:] + [carries[n]]
    return product + acc
```

```python
for n in (8, 16, 32):
    c = multiplier_circuit(n)
    print(f"{n} 位阵列乘法器：{c.size()} 个门，最长路径 {depth(c)} 级")
```

```text
8 位阵列乘法器：633 个门，最长路径 70 级
16 位阵列乘法器：2673 个门，最长路径 150 级
32 位阵列乘法器：10977 个门，最长路径 310 级
```

`test.py` 对 1 到 5 位的乘法器穷举，对 8 位和 16 位的用随机数和边界值测试，乘积都与 Python 的乘法一致。但 32 位的阵列乘法器有上万个门，最长路径 310 级，是 ALU 的十倍。实际的乘法器从两个方向改进。一是减少要加的部分积：改进的布斯编码（Booth encoding）每次看乘数相邻的三位，把每两位变成一个部分积，部分积的个数可以减半。二是改变加法的方式：进位保留加法器（carry-save adder）先不传递进位，把三个数相加变成两个数，用这种加法器组成的华莱士树（Wallace tree）把 n 个部分积压缩成两个数只需要对数级的级数，最后再用一个快速加法器把它们加起来。另一种完全不同的做法是只用一个加法器，每个时钟周期加一行，n 个周期算完，这需要寄存器保存中间结果，是下一小节的内容。

## 除法器与浮点运算单元

除法同样可以照搬竖式。每一步把余数左移一位，带入被除数的下一位，然后试着减去除数：如果够减，就保留减法的结果，商的这一位为 1；如果不够减，就保留原来的余数，商的这一位为 0。“够不够减”看减法结果的符号位，“保留哪一个”是一个选择器。这种方法叫恢复余数除法（restoring division）。

![除法的一步。减法器试着从余数中减去除数，结果的符号位决定商的这一位，并控制选择器保留减法的结果或原来的余数。](fig/divider.svg){width=70%}

与乘法不同，除法的每一步都要等上一步的余数，各步无法像部分积那样同时进行。所以处理器的除法器通常是迭代的，用同一个减法器循环几十个周期，一次求出一位或几位商。

浮点数按 IEEE 754 标准表示，由符号、阶码和尾数三部分组成，它的绝对值是尾数乘以 2 的阶码次方（阶码存储时加了一个偏置），规格化的尾数形如 1.xxx，整数部分的 1 不必存储。两个浮点数相加不能直接把尾数相加，因为它们的小数点不一定对齐。浮点加法分三步：先对阶，比较两个阶码，把阶码小的数的尾数右移，移的位数是阶码之差；再把尾数相加或相减；最后规格化，结果可能多出一位整数位，也可能因为相减而最高位变成 0，需要左移或右移尾数并调整阶码，最后舍入到规定的位数。

![浮点加法的三个阶段，下面是一个例子：1.100 乘以 2 的 3 次方加上 1.01 乘以 2 的 2 次方。](fig/fpadd.svg){width=100%}

这三步用到的部件本小节都已经有了：对阶要一个减法器和一个桶形移位器，相加要一个加法器，规格化要一个数出前导 0 个数的电路和一个移位器。浮点乘法反而更简单，尾数相乘、阶码相加即可。因为路径很长，浮点运算单元通常切成几级流水线，一次运算要几个时钟周期。

::: 参见
想亲手搭一遍：Nand2Tetris 的第 2 章从半加器和全加器出发，在硬件描述语言中搭出加法器和一个简单的 ALU；伯克利 CS61C 的实验在 Logisim 中搭出 ALU。
:::

## 参考来源

- 伯克利 CS61C《Great Ideas in Computer Architecture》：2026 秋 L19 "SDS IV Blocks and ALU"；课程笔记中的 "Adder/Subtractor" 和 "Arithmetic Logic Unit" 两节
- 苏黎世联邦理工学院《Digital Design and Computer Architecture》：2026 春 Lecture 2 "Combinational Logic"、Lecture 3 "Combinational Logic II and Sequential Logic" 中关于加法器的部分
- 《The Elements of Computing Systems》（Nand2Tetris）：第 2 章 "Boolean Arithmetic"
- Sarah Harris、David Harris：《Digital Design and Computer Architecture: RISC-V Edition》第 5 章 "Digital Building Blocks" 中的 "Arithmetic Circuits" 与 "Number Systems" 两节
- David Patterson、John Hennessy：《Computer Organization and Design: RISC-V Edition》第 3 章 "Arithmetic for Computers"，以及附录 A 中关于 ALU 与先行进位的部分
- Neil Weste、David Harris：《CMOS VLSI Design》第 11 章 "Datapath Subsystems"
- P. M. Kogge, H. S. Stone, "A Parallel Algorithm for the Efficient Solution of a General Class of Recurrence Equations", IEEE Transactions on Computers, 1973；C. S. Wallace, "A Suggestion for a Fast Multiplier", IEEE Transactions on Electronic Computers, 1964；A. D. Booth, "A Signed Binary Multiplication Technique", 1951
- IEEE Std 754-2019, "IEEE Standard for Floating-Point Arithmetic"

本小节的图均为本书自绘，源文件在 `fig/` 目录；代码在 `code/` 目录。
