# 流水线

上一小节的单周期处理器让一条指令在一个时钟周期里走完取指、译码、执行、访存、写回五个阶段。周期必须长到能容纳最慢的 `lw`，而在任何时刻，大部分电路都闲着。本小节把同一台机器切成五级，让五条指令同时处在不同的阶段，于是每个周期都有一条指令完成。

仍然沿用上一小节的方法：从单周期机器出发，每一步只加入一样东西，每一步都给出一份 C 模拟器和对应的数据通路图。单周期机器就是上一小节第 7 步（`code/single.c`），异常的版本是第 8 步（`code/single-trap.c`）；两者原样复制到了本小节的 `code/` 下，用来做标准答案。此外还要用时空图（spacetime diagram）观察指令怎样在流水线里前进，纵向是指令，横向是时钟周期，每个格子是该指令在这个周期里所处的阶段。

这里只讨论顺序（in-order）流水线，即指令按程序顺序进入，也按程序顺序离开。让分支预测得更准见“分支预测与取指”小节，让指令乱序执行见“超标量与乱序执行”小节。

## 把一条指令切成五段

上一小节给出了一组典型延迟，`lw` 的五个阶段依次要 200、100、200、200、100 ps，单周期处理器的时钟周期是 800 ps。如果在相邻两个阶段之间放一组寄存器，每个周期只让指令前进一个阶段，那么周期只需要容纳最慢的那一段，即 200 ps。一条指令的执行时间并没有缩短，反而变成了五个周期共 1000 ps，但是同一时刻有五条指令各占一段，每 200 ps 就有一条指令完成。

![单周期与流水线完成三条指令的对比。流水线的每一级只需要 200 ps，下一条指令在上一条指令离开取指级之后立刻开始。](fig/timeline-compare.svg){width=92%}

完成三条指令，单周期处理器要 2400 ps，流水线要 1400 ps。指令越多越接近稳态：执行 n 条指令，单周期处理器要 800n ps，流水线要 200(n+4) ps，比值趋近于 4。理想的提速并没有达到级数 5，因为五个阶段的延迟并不均匀，周期只能取最长的一段；这里还忽略了每组流水线寄存器自身的延迟。流水线改善的是吞吐率（throughput），也就是单位时间里完成的指令条数；一条指令的延迟（latency）并没有改善。

::: 要点
流水线让不同指令的不同阶段在时间上重叠，周期由最慢的一级决定。代价是一条指令要经过更多级寄存器，而且相邻的指令之间可能互相依赖，这些依赖就是后面几步要处理的冒险。
:::

## 第 0 步　五级与流水线寄存器

先把单周期数据通路按阶段切开。取指（IF）级包含 PC、PC+4 和指令存储器；译码（ID）级包含控制存储器、寄存器堆的读口和立即数生成；执行（EX）级包含 ALU、两个操作数选择器和分支判断；访存（MEM）级包含数据存储器；写回（WB）级把结果写回寄存器堆。相邻两级之间放一组寄存器，共四组，分别叫 IF/ID、ID/EX、EX/MEM 和 MEM/WB。

![第 0 步把单周期数据通路切成五级，蓝色的是新加入的四组流水线寄存器。黑色的部件和连线与单周期处理器相同，灰底的是状态元件。写回数据从 MEM/WB 寄存器送回译码级的寄存器堆。](fig/pipeline-0.svg){width=100%}

一条指令后面的阶段需要它前面阶段产生的所有信息，所以流水线寄存器要把这些信息一并向后传。

| 寄存器 | 保存的内容 |
|---|---|
| IF/ID | 指令的地址 `pc` 和指令本身 |
| ID/EX | `pc`、从寄存器堆读出的两个值 `ra` 和 `rb`、立即数 `imm`、目的寄存器编号 `rd`、整组控制信号 |
| EX/MEM | 运算结果、要写进存储器的数据 `sdata`、`rd`、控制信号 |
| MEM/WB | 最终写回寄存器的值、`rd`、控制信号 |

控制信号只在译码级查一次控制存储器，之后跟着指令一级一级往后传，每一级用到自己需要的那几位。模拟器里直接把整个 `Ctrl` 结构体复制进各级寄存器，用不到的位只是被带着走，这和硬件上让线穿过寄存器是等价的。四个结构体和对应的寄存器如下：

```c
// 四组流水线寄存器。live 为 1 表示其中是一条真正的指令，为 0 表示是一个气泡；
// 全部清零的结构体就是气泡，它的控制信号全为 0，不会改变任何状态。
typedef struct { int live; uint32_t pc, inst; } IFID;
typedef struct {
  int live; uint32_t pc, ra, rb, imm; Ctrl c; int sub; uint32_t rd, rs1, rs2;
} IDEX;
typedef struct { int live; uint32_t res, sdata; Ctrl c; uint32_t rd; } EXMEM;
typedef struct { int live; uint32_t wb; Ctrl c; uint32_t rd; } MEMWB;

static IFID ifid;
static IDEX idex;
static EXMEM exmem;
static MEMWB memwb;
```

每个结构体都有一个 `live` 域。流水线刚启动时寄存器里没有指令，以后停顿或冲刷时也要往里放“什么也不做”的内容。这种内容叫气泡（bubble）。全部清零的结构体就是气泡，它的控制信号全为 0，既不写寄存器也不写存储器，也不是分支，因此不会改变任何状态；`live` 为 0 只是告诉统计代码“这里没有真正的指令”，以便数出完成了多少条指令。

指令存储器和数据存储器是分开的，寄存器堆有两个读口和一个写口，ALU 只在执行级出现，所以任何两条指令都不会在同一个周期里争用同一个部件。这类争用叫结构冒险（structural hazard），这个五级流水线天然没有它。

现在改写 `step()`。每个周期里，五级各做自己的事，同时前进。在 C 里表达“同时”的办法是先复制出一份本周期开始时的寄存器，各级只读这份副本，把新值写进真正的寄存器：

![一个周期里各级的求值顺序。各级只读副本，写入真正的寄存器和存储器，因此互不干扰。](fig/order.svg){width=80%}

```c
void step(void) {
  // 本周期开始时各流水线寄存器的值。各级都从这份副本读，把新值写进真正的寄存器，
  // 因此五级之间互不干扰，和硬件里所有寄存器在时钟沿同时更新是一致的。
  IFID f = ifid; IDEX d = idex; EXMEM e = exmem; MEMWB m = memwb;

  // WB：寄存器堆在前半个周期写入，所以后面的译码级在同一个周期里就能读到新值
  if (m.c.regwen && m.rd != 0) x[m.rd] = m.wb;
  retired += m.live;

  // MEM：访问数据存储器，并在这一级选出最终写回寄存器的值
  uint32_t rdata = DMEM(e.res);
  if (e.c.memrw) DMEM(e.res) = e.sdata;
  memwb = (MEMWB){ e.live, e.c.wbsel == WB_MEM ? rdata : e.res, e.c, e.rd };

  // EX：ALU、分支判断
  uint32_t a = d.c.asel ? d.pc : d.ra;
  uint32_t b = d.c.bsel ? d.imm : d.rb;
  uint32_t alu = d.sub ? a - b : a + b;
  int taken = d.c.jump || (d.c.branch && d.ra == d.rb);
  exmem = (EXMEM){ d.live, d.c.wbsel == WB_PC4 ? d.pc + 4 : alu, d.rb, d.c, d.rd };

  // ID：译码、读寄存器堆、查控制存储器、生成立即数
  uint32_t inst = f.inst;
  Ctrl c = rom[BITS(inst, 6, 0)];
  uint32_t rd = BITS(inst, 11, 7), rs1 = BITS(inst, 19, 15), rs2 = BITS(inst, 24, 20);
  uint32_t imm =
    c.immsel == IMM_I ? SEXT(BITS(inst, 31, 20), 12) :
    c.immsel == IMM_S ? SEXT(BITS(inst, 31, 25) << 5 | BITS(inst, 11, 7), 12) :
    c.immsel == IMM_B ? SEXT(BITS(inst, 31, 31) << 12 | BITS(inst, 7, 7) << 11 |
                             BITS(inst, 30, 25) << 5  | BITS(inst, 11, 8) << 1, 13) :
                        SEXT(BITS(inst, 31, 31) << 20 | BITS(inst, 19, 12) << 12 |
                             BITS(inst, 20, 20) << 11 | BITS(inst, 30, 21) << 1, 21);
  int sub = (c.alusel == ALU_FUNCT && BITS(inst, 30, 30));
  idex = (IDEX){ f.live, f.pc, x[rs1], x[rs2], imm, c, sub, rd, rs1, rs2 };

  // IF：取指，PC 默认加 4，遇到跳转时用 EX 级算出的目标
  ifid = (IFID){ 1, pc, imem[pc / 4] };
  pc = taken ? alu : pc + 4;
}
```

各级是按写回、访存、执行、译码、取指的顺序，也就是从后往前写的。由于各级只读副本，这个顺序对流水线寄存器并不重要，它只对寄存器堆重要：写回级先写，译码级后读，等于寄存器堆在周期的前半拍写、后半拍读，写回与译码在同一个周期里的两条指令因此不会发生冲突。教科书的数据通路里往往要为此专门画一条绕过寄存器堆的线，这里的顺序已经隐含了它。

分支和 `jal` 的目标在执行级算出，PC 因此要到这一级才被改写；而在此之前，后面的两条指令已经被取了进来，这个问题留到第 6 步解决。

## 第 1 步　理想流水线

第 0 步的机器还没有任何保护。要让它得出正确的结果，只能由程序员手工避开所有冒险，办法是让相互依赖的指令离得足够远，并在每条分支后面补上两条什么也不做的指令。我们用 `addi x0, x0, 0` 作为 `nop`。求和循环改写如下：

```python
# 理想流水线用：数据相关的两条指令之间至少隔两条，分支后面补两个 nop
SUM_NOP = [addi(1, 0, 0), addi(2, 0, 10), NOP, NOP,
           add(1, 1, 2), addi(2, 2, -1), NOP, NOP,
           beq(2, 0, 24), NOP, NOP, beq(0, 0, -28), NOP, NOP,
           sw(1, 512, 0), lw(3, 512, 0)]
```

每个依赖的写入者和使用者之间至少隔两条指令：写入者在第 5 个周期的前半拍写寄存器，使用者恰好在同一周期的后半拍读出。每条分支后面各有两个 `nop`，它们会在分支生效之前被执行掉。

![理想流水线。蓝色的两个格子在同一个周期，寄存器堆在前半个周期写入，译码级在后半个周期读到新值。](fig/timeline-ideal.svg){width=70%}

这份测试程序的写法由 `test.py` 里的 `check` 函数检查。它把程序放进模拟器运行，要求三件事同时成立：最终的寄存器和内存与单周期处理器运行同一程序的结果完全相同；完成的指令条数正确；周期数与一个独立的计时模型给出的数恰好相等，并且少跑一个周期时还差一条指令完成。

```python
def check(stage, prog, steps=None, single="single", delay=0, name="", **mode):
    """在 stage 上运行 prog，与单周期处理器运行同一个程序的结果比较，并检查周期数。"""
    tr = trace(prog, steps, delay)
    n = sum(t["kind"] != "trap" for t in tr)
    C = cycles(tr, **mode)
    ref = state(run(single, len(tr), prog))
    got, short, long_ = run(stage, C, prog), run(stage, C - 1, prog), run(stage, C + 5, prog)
    ok = state(got) == ref and retired(got) == n and retired(short) == n - 1 and state(long_) == ref
    print("PASS" if ok else "FAIL", stage, name, f"{C} 个周期完成 {n} 条指令",
          "" if ok else f"\n  得到 {got}\n  期望 {ref} retired={n}")
    return ok, C, n
```

计时模型会在后面介绍。理想流水线执行了 103 条指令（其中 60 条是 `nop`，真正的指令只有 43 条），用了 107 个周期，比指令数多出的 4 个周期是流水线的填充时间，最后一条指令比第一条晚 4 个周期完成。

## 第 2 步　数据冒险

把 `nop` 去掉，同一台机器就会出错。下面的程序里，第二条指令要读第一条指令写的 `x1`：

```python
RAW = [addi(1, 0, 5), addi(2, 1, 1), add(3, 1, 2), sw(3, 512, 0)]          # 连续的数据相关
```

```python
    wrong("p0", RAW, 4, "连续相关", "x1=5 x2=1"),
```

测试固定了出错的结果 `x1=5 x2=1`，正确的结果应当是 `x2=6`：`addi x2, x1, 1` 读到的是 `x1` 还没有写入时的旧值 0。第三条 `add` 同样读到旧值，所以 `x3` 仍然是 0。出错的原因在时空图里一目了然：

![数据冒险。addi 在第 5 个周期才把 x1 写进寄存器堆，而后两条指令在第 3、4 个周期就读了它。](fig/timeline-hazard.svg){width=70%}

这类依赖叫写后读（read after write，RAW）冒险，它的原因是指令之间有真正的数据依赖，写入者的结果要经过执行、访存两级才送到寄存器堆，而读者在写入者之后一条就要读。另外两类依赖，读后写（WAR）和写后写（WAW），在这个顺序流水线里不会引起问题，因为所有指令都在写回级、按程序顺序写寄存器，写之前的读早已完成。

同一个循环如果只在分支后补上 `nop`、数据相关留给硬件，在没有任何保护的机器上运行同样会出错，循环不会在 `x2` 减到 0 时退出，`x2` 一路减成了负数。后面几步用同一个程序（`SUM_B`）检验硬件是否把冒险处理对了。

## 第 3 步　用停顿解决数据冒险

最直接的办法是让读者等一等。译码级发现这条指令要读的寄存器正被执行级或访存级里的指令写，就让它原地停下，直到写入者走到写回级。停下的时候，PC 和 IF/ID 都保持不变，后面的指令也不再前进；已经走在前面的指令继续走，因此要向 ID/EX 送一个气泡，让执行级这个周期什么也不做。这个办法叫流水线互锁（interlock）。

![第 3 步加入冒险检测单元。它比较译码级的 rs1、rs2 与 ID/EX、EX/MEM 的 rd，发现冲突时让 PC 与 IF/ID 保持，并清空 ID/EX。](fig/pipeline-1.svg){width=100%}

译码级要先判断这条指令是否真的读了某个源寄存器。`addi` 的指令编码里第 24 到 20 位是立即数的一部分，恰好落在 `rs2` 的位置，如果不加区分，就会因为立即数碰巧等于某个正在被写的寄存器编号而白白停顿。控制信号里没有直接的“读 rs1”“读 rs2”两位，我们从已有的位推出来。选择 PC 作第一个操作数的指令（`jal` 和分支）不经过 `rs1`，但分支要用 `rs1` 做比较，所以分支仍然读它；选择立即数作第二个操作数的指令不读 `rs2`，但 `sw` 要读它作为写入的数据，分支也要读它。

```c
// 控制信号为 c、目的寄存器为 rd 的指令，是否会写寄存器 r。
static int writes(Ctrl c, uint32_t rd, uint32_t r) { return c.regwen && rd != 0 && rd == r; }
```

```c
  // 冒险检测：这条指令要读的寄存器，如果正被 EX 或 MEM 级里的指令写，就停顿
  int use1 = !c.asel || c.branch;                 // 这条指令是否真的读 rs1
  int use2 = !c.bsel || c.memrw || c.branch;      // 是否真的读 rs2
  int stall = (use1 && (writes(d.c, d.rd, rs1) || writes(e.c, e.rd, rs1))) ||
              (use2 && (writes(d.c, d.rd, rs2) || writes(e.c, e.rd, rs2)));
  if (stall) idex = (IDEX){0};                    // 向 EX 级送一个气泡
  else idex = (IDEX){ f.live, f.pc, x[rs1], x[rs2], imm, c, sub, rd, rs1, rs2 };

  // IF：停顿时 IF/ID 和 PC 都保持不变，下个周期重新译码同一条指令
  if (!stall) ifid = (IFID){ 1, pc, imem[pc / 4] };
  if (taken) pc = alu;
  else if (!stall) pc = pc + 4;
```

![停顿。add 在译码级等了两个周期，直到 addi 写回，后面的指令也跟着推迟。蓝色格子是停顿的周期。](fig/timeline-stall.svg){width=70%}

在 `SUM_B` 上，停顿机器用了 107 个周期完成 81 条指令，其中有 22 个周期是停顿。这与第 1 步里在同一个循环里多插 22 条 `nop` 的总周期数完全一样，只是插入气泡的工作交给了硬件。但这样 CPI 已经升到 1.32：一条紧挨着的依赖要付出两个周期。

## 第 4 步　前递

写入者的结果其实在执行级结束时就已经算出来了，白白等到写回级太可惜。前递（forwarding，也叫旁路 bypassing）把结果直接从后面的流水线寄存器送回 ALU 的输入：这条指令在执行级要用的值，如果还在 EX/MEM 或 MEM/WB 里，就直接取，不必等寄存器堆。

![第 4 步在执行级的两个操作数上各加一个选择器 FwdA 和 FwdB，把 EX/MEM 的结果和 MEM/WB 的写回值送回来。前递之后不再需要停顿，冒险检测单元暂时撤去。](fig/pipeline-2.svg){width=100%}

选择器的规则很简单：先看比这条指令早一条的指令（现在在 EX/MEM 里）是否要写这个寄存器，再看早两条的（在 MEM/WB 里），都不是就用译码级读出的值。两条指令都要写同一寄存器时，后写的是更近的那一条，所以 EX/MEM 优先。`x0` 永远是 0，不能被前递覆盖。

```c
// 前递选择器：r 是要读的寄存器编号，v 是译码级读出的旧值。
// 如果更早的指令还没写回但已经算出了结果，就直接取它的结果，更近的指令优先。
static uint32_t fwd(uint32_t r, uint32_t v, EXMEM e, MEMWB m) {
  if (r != 0 && e.c.regwen && e.rd == r) return e.res;     // 来自 EX/MEM 寄存器
  if (r != 0 && m.c.regwen && m.rd == r) return m.wb;      // 来自 MEM/WB 寄存器
  return v;
}
```

执行级用前递后的值做运算、做分支比较，也用它作为要写进存储器的数据，因为 `sw` 的数据也可能刚由前一条指令算出来：

```c
  // EX：ALU、分支判断
  uint32_t ra = fwd(d.rs1, d.ra, e, m), rb = fwd(d.rs2, d.rb, e, m);
  uint32_t a = d.c.asel ? d.pc : ra;
  uint32_t b = d.c.bsel ? d.imm : rb;
  uint32_t alu = d.sub ? a - b : a + b;
  int taken = d.c.jump || (d.c.branch && ra == rb);
  exmem = (EXMEM){ d.live, d.c.wbsel == WB_PC4 ? d.pc + 4 : alu, rb, d.c, d.rd };
```

![前递。蓝色箭头是从后面的流水线寄存器送回执行级的前递通路，各条指令不再需要停顿。](fig/timeline-fwd.svg){width=70%}

同一个 `SUM_B` 现在只要 85 个周期，没有任何停顿，CPI 降到 1.05。

## 第 5 步　load-use 冒险

前递解决不了所有问题。`lw` 的结果要到访存级结束时才从存储器读出来，而紧随其后的指令在同一个周期的执行级就要用这个值。执行级和数据存储器是前后两级，时间上无论如何不可能把数据送到。我们用一段短程序检验：

```python
LU = [addi(1, 0, 7), sw(1, 512, 0), lw(2, 512, 0), add(3, 2, 2), sw(3, 516, 0)]  # lw 后紧跟使用
```

`lw x2, 512(x0)` 后面紧跟 `add x3, x2, x2`。没有对应保护的第 4 步机器会把 `lw` 的地址 512 当作它的结果前递，得出 `x3=1024`，而不是 14。测试把这个出错的结果也固定下来，以证明这种冒险真实存在。解决办法是只在这种情况下仍然停顿一个周期：

![第 5 步让冒险检测单元回来，只处理 load-use 这一种情况。除了 rs1 与 rs2，它还要知道 ID/EX 里的指令是不是 lw。](fig/pipeline-3.svg){width=100%}

```c
  // 冒险检测：EX 级是 lw，而本条指令要读它的目标寄存器，就停顿一个周期
  int use1 = !c.asel || c.branch;                 // 这条指令是否真的读 rs1
  int use2 = !c.bsel || c.memrw || c.branch;      // 是否真的读 rs2
  int stall = d.c.wbsel == WB_MEM && ((use1 && writes(d.c, d.rd, rs1)) ||
                                      (use2 && writes(d.c, d.rd, rs2)));
  if (stall) idex = (IDEX){0};                    // 向 EX 级送一个气泡
  else idex = (IDEX){ f.live, f.pc, x[rs1], x[rs2], imm, c, sub, rd, rs1, rs2 };
```

停顿一个周期之后，`lw` 走到写回级，它的结果又可以从 MEM/WB 前递给 `add`：

![load-use 冒险。add 停顿一个周期，再从 MEM/WB 前递。](fig/timeline-lu.svg){width=70%}

这 5 条指令的程序因此要 10 个周期，而不是 9 个。编译器知道这个规则，会尽量在 `lw` 与使用者之间排进一条无关的指令，来避免这一个气泡。

## 第 6 步　控制冒险与冲刷

分支和 `jal` 在执行级才知道是否跳转，那时后面的两条指令已经被取进来了。我们不能指望程序员在每个分支后面补两个 `nop`，所以让硬件承担。最简单的策略是预测不跳转（predict not taken）：取指级不管有没有分支，一律顺序取下去，等分支在执行级确认成立，再把错误路径上的两条指令，一条在译码级，一条刚取进来，都换成气泡，PC 改成目标地址。这个动作叫冲刷（flush）。分支不成立时什么也不用做，没有损失。

![第 6 步让分支比较的结果（BrEq）与 jal 一起决定是否冲刷。冲刷清空 IF/ID 和 ID/EX。](fig/pipeline-4.svg){width=100%}

代码上只改动取指级和送往执行级的那一行：

```c
  if (stall || taken) idex = (IDEX){0};           // 停顿或冲刷时，向 EX 级送一个气泡
  else idex = (IDEX){ f.live, f.pc, x[rs1], x[rs2], imm, c, sub, rd, rs1, rs2 };

  // IF：默认预测不跳转，一直顺序取指；EX 级发现要跳转时，把已经取进来的两条指令冲刷掉。
  // 停顿时 IF/ID 和 PC 都保持不变，下个周期重新译码同一条指令。
  if (taken) { ifid = (IFID){0}; pc = alu; }
  else if (!stall) { ifid = (IFID){ 1, pc, imem[pc / 4] }; pc = pc + 4; }
```

![冲刷。分支在第 3 个周期的执行级成立，两条错误路径上的指令作废，下个周期从目标处取指。](fig/timeline-flush.svg){width=70%}

至此，求和循环可以直接用原来的程序，不再需要任何手工插入的 `nop`。43 条指令里有 10 次跳转（9 次循环回跳，加最后一次退出循环的分支），每次损失两个周期，总共 4 + 43 + 20 = 67 个周期，CPI 是 1.56。其中大部分损失来自这个循环里每 4 条指令就有一次跳转。真实程序的分支没有这么密，但每一次跳转的代价会随流水线的加深而增长，这就是下一小节要用分支预测来减少这笔损失的原因。

早期的一些处理器（例如 MIPS）采用另一种办法，叫延迟槽（delay slot）：规定分支之后的那一条指令总是被执行，把冲刷的负担交给编译器。第 1 步里手工补的 `nop` 就相当于没有填好的延迟槽。随着流水线加深，一个槽远远不够，这种办法逐渐被放弃，RISC-V 也没有采用。

## 第 7 步　精确异常

上一小节第 8 步里，异常在一条指令执行的当口立即处理：把 PC 存进 `mepc`、跳到 `mtvec`。流水线里同一时刻有五条指令，异常发生时，前面的指令可能还没做完，后面的指令已经开始执行了。处理程序要看到的状态必须是这样：异常指令之前的所有指令都已经完成，它自己和之后的指令都没有产生任何效果，`mepc` 指向异常指令。满足这一点的异常叫精确异常（precise exception）。不精确的异常很难让操作系统恢复现场，也就谈不上从缺页异常中恢复后再重新执行那条指令。

解决的办法是不要立即处理异常，而是把它当作指令的一个属性记下来，随着指令一起走到写回级，在那里统一处理。到写回级，这条指令之前的所有指令都已经写回，它之后的指令还没有写任何状态（寄存器只在写回级写，而存储器恰好在写回级的同一周期有一条更年轻的指令正在访存，必须阻止它）。于是在写回级统一做三件事：写 `mepc` 和 `mcause`，把 PC 改成 `mtvec`，把所有四个流水线寄存器清空。

这个版本把上一小节第 8 步的几个部分搬进流水线。译码级识别非法指令和 `ecall`，把 `cause` 记在 ID/EX 里，并且把控制信号清零，这条指令从此不再有任何副作用；`cause` 为 0 表示没有异常。这个 `cause` 与 `pc` 沿着 EX/MEM、MEM/WB 一直传到写回级。

![第 7 步在各级寄存器里加入 pc 与 cause，并在写回级加入异常处理逻辑，它向 PC 输出新的取指地址，同时清空整个流水线。csrrw 在执行级读写 CSR，图中没有画出。](fig/pipeline-5.svg){width=100%}

```c
uint32_t mepc, mcause, mtvec;              // 控制状态寄存器（CSR）
enum { SYS_NONE, SYS_CSRRW, SYS_MRET };    // SYSTEM 类指令的种类

static uint32_t *csr_ptr(uint32_t csr) {
  return csr == 0x305 ? &mtvec : csr == 0x341 ? &mepc : csr == 0x342 ? &mcause : 0;
}
```

```c
  uint32_t csr = BITS(inst, 31, 20), cause = 0;
  int sysop = SYS_NONE;
  if (!c.valid) cause = 2;                        // 非法指令
  else if (c.sys) {
    if (inst == 0x00000073) cause = 11;           // ecall
    else if (inst == 0x30200073) sysop = SYS_MRET;
    else if (BITS(inst, 14, 12) == 1 && csr_ptr(csr)) sysop = SYS_CSRRW;
    else cause = 2;
  }
  if (!f.live) cause = 0;                         // 气泡不会引发异常
  if (cause) c = (Ctrl){0};                       // 引发异常的指令不再有任何控制信号
```

写回级的处理和上面的顺序一致。`mret` 也在写回级改写 PC，这样无论异常还是返回，改 PC 和清空流水线的动作都集中在一处：

```c
  // WB：异常在这里统一处理。指令走到这里，说明它前面的指令都已经完成
  int wbflush = 0; uint32_t wbtarget = 0;
  if (m.cause) {                                  // 这条指令引发了异常，它本身不改变任何状态
    mepc = m.pc; mcause = m.cause;
    wbflush = 1; wbtarget = mtvec;
  } else {
    if (m.c.regwen && m.rd != 0) x[m.rd] = m.wb;
    retired += m.live;
    if (m.sysop == SYS_MRET) { wbflush = 1; wbtarget = mepc; }
  }
```

访存级需要知道写回级这一刻是否有异常，如果有，更年轻的那条指令不许写存储器；最后，在 `step()` 的末尾清空所有寄存器：

```c
  // MEM：若写回级刚刚发生了异常，这一级里更年轻的指令不能再写存储器
  uint32_t rdata = DMEM(e.res);
  if (e.c.memrw && !wbflush) DMEM(e.res) = e.sdata;
  memwb = (MEMWB){ e.live, e.pc, e.c.wbsel == WB_MEM ? rdata : e.res, e.c, e.rd,
                   e.cause, e.sysop };
```

```c
  // 写回级发现异常（或执行 mret）时，更年轻的指令全部作废，从新的 PC 重新取指
  if (wbflush) {
    ifid = (IFID){0}; idex = (IDEX){0}; exmem = (EXMEM){0}; memwb = (MEMWB){0};
    pc = wbtarget;
  }
```

![精确异常。非法指令在写回级被处理，此时 sw 恰好在访存级，被阻止写存储器；后面所有的指令都作废。](fig/timeline-exc.svg){width=70%}

还有一类指令需要特别处理。`csrrw` 要读写 CSR，而 CSR 的写入如果乱了序，`mepc` 就会被后面的指令提前改掉。简单的做法是让它在译码级一直等，直到前面的指令全部离开流水线，也就是让它独占流水线，然后它在执行级读写 CSR：

```c
  // 冒险检测：EX 级是 lw，而本条指令要读它的目标寄存器，就停顿一个周期；
  // csrrw 要等前面的指令全部离开流水线才能进入 EX 级
  int use1 = !c.asel || c.branch;                 // 这条指令是否真的读 rs1
  int use2 = !c.bsel || c.memrw || c.branch;      // 是否真的读 rs2
  int stall = d.c.wbsel == WB_MEM && ((use1 && writes(d.c, d.rd, rs1)) ||
                                      (use2 && writes(d.c, d.rd, rs2)));
  if (sysop == SYS_CSRRW && (d.live || e.live || m.live)) stall = 1;
  if (stall || taken) idex = (IDEX){0};           // 停顿或冲刷时，向 EX 级送一个气泡
  else idex = (IDEX){ f.live, f.pc, x[rs1], x[rs2], imm, c, sub, rd, rs1, rs2,
                      cause, sysop, csr };
```

```c
  if (d.sysop == SYS_CSRRW) {
    uint32_t *r = csr_ptr(d.csr), old = *r;
    *r = ra;
    res = old;
  }
```

本小节的测试把异常放在了最苛刻的位置。一段程序先设置 `mtvec`，随后执行一条非法指令；紧跟在非法指令后面的是一条 `sw x1, 600(x0)`，如果阻止存储器写入的逻辑有误，`M[600]` 就会变成 9。测试要求最终状态与单周期处理器逐字相同，因此 `M[600]` 必须为 0，同时周期数也要对。把阻止写入的条件去掉，测试就会报错。另一段程序沿用上一小节的 `ecall` 加非法指令的例子，在流水线里用 51 个周期完成了 14 条指令，每次进入处理程序、每次 `mret` 都损失四个周期。

如果同一时刻有多条指令在不同的级里引发了异常，哪一个先被处理呢？总是年纪最大的那条，因为它最先到达写回级，更年轻的那条在它被处理时一起作废。这样无论各级发现异常的先后顺序如何，处理的顺序总等于程序的顺序，这是精确异常的另一个好处。本小节的模拟器只在译码级检测异常；访存级的缺页或地址对齐错误可以用同样的方式，把 `cause` 填进 EX/MEM 或 MEM/WB 即可。

## CPI 与流水线深度

现在可以回头看整条演进线索。程序的执行时间等于指令条数乘以 CPI（每条指令平均花多少个周期），再乘以周期长度。流水线缩短了周期，每一步演进都在降低 CPI。`test.py` 里有一个与模拟器完全独立的计时模型，它只看程序实际执行的指令序列，按下面几条规则预测总周期数。第一条指令在第 3 个周期进入执行级，之后每条指令至少比前一条晚一个周期进入。只靠停顿时，使用者进入执行级要比写入者晚三个周期；有了前递之后，只有 `lw` 的使用者要比 `lw` 晚两个周期。分支成立时，后继指令要晚两个周期；异常和 `mret` 使后继指令晚五个周期；`csrrw` 要等前一条指令离开流水线。每个阶段的模拟器都必须恰好符合这个模型。

```python
def cycles(tr, stall=False, loaduse=False, flush=False, exc=False):
    e, last = [], {}
    for i, t in enumerate(tr):
        lo = e[-1] + 1 if e else 3
        for r in t["src"]:
            if r and r in last:
                p = last[r]
                if stall: lo = max(lo, e[p] + 3)                       # 等写回完成
                elif loaduse and tr[p]["kind"] == "load": lo = max(lo, e[p] + 2)
        if i and flush and tr[i - 1]["taken"]: lo = max(lo, e[-1] + 3)   # 冲刷两条指令
        if i and exc and tr[i - 1]["kind"] in ("trap", "mret"): lo = max(lo, e[-1] + 5)
        if i and exc and t["kind"] == "csrrw": lo = max(lo, e[-1] + 4)   # 等流水线排空
        e.append(lo)
        if t["rd"] and t["kind"] not in ("store", "branch"): last[t["rd"]] = i
    return e[-1] + 2
```

同一个求和任务在各个版本上的完成时间如下，周期长度按单周期 800 ps、流水线 200 ps 计，忽略流水线寄存器的延迟：

![同一个求和任务在各个版本上的完成时间。单周期处理器 CPI 为 1，但周期长。流水线加上冲刷后总时间仍不到一半。](fig/cpi.svg){width=90%}

流水线版本最后比单周期处理器快了约 2.6 倍，与理想的 4 倍之间的差距主要是因为这个循环分支极密。四个流水线版本的 CPI 依次是 1.04（手工插入 `nop`）、1.32（停顿）、1.05（前递）和 1.56（冲刷）。前三个版本执行的程序里带有 `nop`，指令条数不同，所以单看 CPI 会产生误导，要比较的是完成同一个任务的总时间。

既然流水线把周期缩短了，为什么不继续切得更细？切成 n 级后，每级的逻辑延迟变成原来的 1/n，但每级都要多付出寄存器的建立和传播延迟，而且分支要等到流水线中部才能判断，误判的损失随级数增长。下面这个简化模型把这些因素放在一起，数字不是实测，而是用来说明趋势：

```python
T, OVERHEAD = 800, 20           # 全部组合逻辑的延迟，以及每级流水线寄存器带来的额外延迟，单位 ps
BRANCH_FLUSH = 0.1              # 平均每条指令里，有多少比例会引起一次冲刷

def time_per_instruction(n):
    cycle = T / n + OVERHEAD                # 切成 n 级，每级的延迟只有原来的 1/n
    penalty = round(0.6 * n) - 1            # 分支在流水线中部才能判断，n = 5 时损失 2 个周期
    cpi = 1 + BRANCH_FLUSH * penalty
    return cycle, cpi, cycle * cpi
```

```text
  1 级  周期   820 ps  CPI 1.00  每条指令   820 ps
  5 级  周期   180 ps  CPI 1.20  每条指令   216 ps
 10 级  周期   100 ps  CPI 1.50  每条指令   150 ps
 20 级  周期    60 ps  CPI 2.10  每条指令   126 ps
 40 级  周期    40 ps  CPI 3.30  每条指令   132 ps
```

每条指令的时间先随着级数增加而下降，到二十级左右不再下降，继续加深反而变慢。历史上 Intel 的 Pentium 4 曾经把流水线加深到二十级以上，很大程度上是为了追求高频率，后来的处理器又回到了较浅的流水线，同时用分支预测和乱序执行来对付冒险。

另一个让执行级变复杂的因素是乘除法和浮点运算：它们不可能在一个 200 ps 的周期里算完。顺序流水线要么让它们占用执行级多个周期，让后面的指令全部等待，要么为它们专门造一个多周期的执行单元，但它们的结果可能晚于后面的指令产生，不加保护会破坏异常的精确性。这些问题在“超标量与乱序执行”小节里会再次出现，它们是引入重排序缓冲的主要动机。

## 真实的顺序流水线核

我们的五级流水线与教科书上的经典 RISC 流水线一致，开源的顺序核既有与它相同的，也有更浅或更深的。

![本节的流水线与几个开源顺序处理器核的流水线划分。](fig/cores.svg){width=80%}

伯克利的 Rocket 核是 Rocket Chip 生成器里的顺序核，采用同样的五级流水线，取指级里放了分支预测，分支在执行级确认。Ibex 面向小型嵌入式场景，默认只有两级，取指一级，译码和执行合为一级，还可以选配一个写回级，目的是把面积和功耗压到最低。CVA6（原名 Ariane）是能运行 Linux 的 64 位核，有六级，在取指前多了一个 PC 生成级，译码之后多了一个发射级，用记分板跟踪各条指令，写回换成了提交。从两级到六级，对应的是不同的设计取舍：越浅的流水线越省面积、冒险越少，越深的越能提高频率。

## 参考来源

- UC Berkeley CS61C《Great Ideas in Computer Architecture》：2026 秋 L23 "Pipeline I"、L24 "Pipeline II"、L25 "Pipeline III"；课程笔记 "Pipelining" 与 "Pipeline Hazards"
- ETH Zürich《Digital Design and Computer Architecture》：2026 春 Lecture 11 "Multi-Cycle & Pipelined Design"、Lecture 12 "Pipelined Processor Design II"、Lecture 13 "Precise Exceptions"
- David A. Patterson, John L. Hennessy,《Computer Organization and Design, RISC-V Edition》第 4 章 "The Processor"，其中的流水线数据通路、冒险检测与前递
- John L. Hennessy, David A. Patterson,《Computer Architecture: A Quantitative Approach》附录 C "Pipelining: Basic and Intermediate Concepts"
- Krste Asanović 等，"The Rocket Chip Generator"，UC Berkeley 技术报告 EECS-2016-17
- F. Zaruba, L. Benini, "The Cost of Application-Class Processing: Energy and Performance Analysis of a Linux-Ready 1.7-GHz 64-Bit RISC-V Core in 22-nm FDSOI Technology", IEEE TVLSI, 2019；PULP 平台关于 Ibex 与 Ariane 的介绍讲义
- RISC-V International：《The RISC-V Instruction Set Manual, Volume II: Privileged Architecture》第 3 章 "Machine-Level ISA"（异常与 `mret`）

本小节的图均为本书自绘，源文件在 `fig/` 目录；代码在 `code/` 目录。
