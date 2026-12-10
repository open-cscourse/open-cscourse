# 运算电路

## 全加器由两个半加器组成

<!-- 大纲 加法 -->

::: {.并排 left=50%}
![](fig/adder-full.svg){width=100%}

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
:::

半加器的异或部分就是上一小节的四个与非门，第一个门的输出取反即为进位。两个半加器的进位不会同时为 1，所以全加器的进位是它们的或。

## 行波进位加法器

::: {.并排 left=45%}
![](fig/ripple.svg){width=100%}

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
```
:::

把全加器首尾相接，进位逐位从低位传到高位。每多一位，最长路径就多 2 级，32 位时达到 68 级。

## 补码把减法变成加法

::: {.并排 left=45%}
![](fig/addsub.svg){width=100%}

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
:::

x − y 等于 x 加上 y 按位取反再加 1。控制线 sub 让 b 的每一位经过异或门取反，同时作为最低位的进位输入补上那个 1。

## 先行进位单元一次求出全部进位

<!-- 大纲 更快的加法 -->

::: {.并排 left=45%}
![](fig/lookahead-cell.svg){width=100%}

```python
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
:::

每一位的生成信号 g 和传播信号 p 同时算出，每个进位都由它们经过两级与非门直接得到，不必等待低位的进位。

## 分组先行进位

::: {.并排 left=54%}
![](fig/lookahead-tree.svg){width=100%}

```python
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
```
:::

每组的组生成信号 G 和组传播信号 P 逐级向上汇总，进位再逐级向下送回。位宽每扩大到 4 倍，进位树只多一层。

## 两种加法器的延迟对比

::: {.并排 left=50%}
![](fig/delay.svg){width=100%}

```python
# 两种加法器的门数和最长路径
for n in (4, 8, 16, 32, 64):
    r, k = adder_circuit(n), adder_circuit(n, lookahead_adder)
    print(f"{n} 位：行波进位 {depth(r)} 级 {r.size()} 门，"
          f"先行进位 {depth(k)} 级 {k.size()} 门")
```
:::

32 位时，行波进位加法器的最长路径是 68 级，分组先行进位只有 16 级，代价是门数从 288 个增加到 517 个。

## 桶形移位器

<!-- 大纲 ALU -->

::: {.并排 left=42%}
![](fig/shifter.svg){width=100%}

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
    fill = and_(c, arith, xs[-1])
    x = mux2_bus(c, left, xs, xs[::-1])
    for k, s in enumerate(shamt):
        x = shift_right_stage(c, x, 1 << k, s, fill)
    return mux2_bus(c, left, x, x[::-1])
```
:::

移位量的第 k 位控制一级“移 2 的 k 次方位”，32 位只需要 5 级选择器。左移通过前后各反转一次变成右移。

## 组合成 ALU

::: {.并排 left=36%}
![](fig/alu.svg){width=100%}

```python
def alu(c, a, b, op, adder=lookahead_adder):
    """ALU。a、b 是操作数，op 是运算码，都是最低位在前。
    返回结果的线列表，以及加减法的结果是否为零。
    移位量取 b 的低 log2(n) 位。比较先做减法：有符号数
    看 N 异或 V，无符号数看有没有进位 C。"""
    n = len(a)
    d = decoder(c, op[::-1])
    sub = or_(c, d[SUB], d[SLT], d[SLTU])
    sums, carries = addsub(c, a, b, sub, adder)
    zero_flag, neg, ovf, carry = flags(c, sums, carries)
    lt = mux2(c, d[SLT], not_(c, carry), xor_(c, neg, ovf))
    shifted = barrel_shifter(c, a, b[:n.bit_length() - 1], d[SLL], d[SRA])
    zero = c.nand()
    candidates = [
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
```
:::

运算码 0 到 9 依次对应十种运算。各部件同时计算，译码后的运算码选出其中一个结果。slt 看减法的 N 异或 V，sltu 看减法有没有进位。

## 移位相加的乘法器

<!-- 大纲 乘除与浮点 -->

::: {.并排 left=42%}
![](fig/mult.svg){width=100%}

```python
def shift_add(a, b, n):
    """移位相加。两个 n 位无符号数的乘积有 2n 位。和竖式
    一样，乘数 b 的第 i 位为 1，就把 a 左移 i 位加进乘积。"""
    product = 0
    for i in range(n):
        if (b >> i) & 1:
            product += a << i
    return product

def array_multiplier(c, xs, ys):
    """阵列乘法器，把 shift_add 的每一轮展开成一行硬件。
    第 i 行让 xs 的每一位与 ys 的第 i 位相与得到部分积，
    再用 n 位加法器把它加进累加的结果。每加完一行，结果
    的最低位不再变化，成为乘积的一位。返回 2n 位的乘积。"""
    n = len(xs)
    zero = c.nand()
    acc = [and_(c, x, ys[0]) for x in xs]
    product = [acc[0]]
    acc = acc[1:] + [zero]
    for i in range(1, n):
        row = [and_(c, x, ys[i]) for x in xs]
        sums, carries = ripple_adder(c, acc, row, zero)
        product.append(sums[0])
        acc = sums[1:] + [carries[n]]
    return product + acc
```
:::

乘数的每一位决定是否把左移后的被乘数加进乘积，阵列乘法器把每一轮展开成一行加法器。32 位时它有上万个门、310 级，实际的乘法器用布斯编码和华莱士树加速。

## 除法器与浮点运算单元

![](fig/divider.svg){width=40%}

![](fig/fpadd.svg){width=84%}

除法的每一步试减除数，由符号位决定商的一位和保留哪个余数，各步只能依次进行。浮点加法分为对阶、相加和规格化三个阶段，用到的都是本小节已有的部件。
