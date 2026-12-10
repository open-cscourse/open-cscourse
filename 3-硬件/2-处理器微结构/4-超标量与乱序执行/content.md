# 超标量与乱序执行

上一小节的五级流水线每个周期最多完成一条指令，所以它的 CPI 不可能小于 1。而且它是顺序的：只要队头的一条指令在等待（等 `lw` 的数据、等一条乘法），后面所有的指令都得跟着等，哪怕它们与队头毫无关系。本小节去掉这两条限制。第一，每个周期同时处理不止一条指令，这样的处理器叫超标量（superscalar）处理器。第二，让指令不按程序的顺序执行，只要一条指令的操作数备齐了就先做它，这叫乱序执行（out-of-order execution）。

怎样让两件事同时成立，而且最终结果还与按顺序一条一条执行完全一样？这是本小节的主线。我们仍然沿着演进线索，从最简单的双发射流水线出发，每一步只加入一样东西：记分板、寄存器重命名、发射队列、重排序缓冲、分支预测错误后的恢复、精确异常、load/store 队列。

## 一台新的模拟器

乱序核的控制逻辑分散在许多个小队列里，很难在上一小节的五级流水线代码上一点一点改出来，所以本小节另写一台周期级的模拟器（`code/` 下的 `core.h` 与各阶段的 `.c` 文件）。它每调用一次 `step()` 就走一个时钟周期，用真实的数据执行指令，同时记录每条指令在每个周期所处的阶段。指令集沿用前两个小节的子集，只加入一条乘法指令，用来制造长延迟。

乘法属于 RISC-V 的 M 扩展。它与 `add` 同为 R 型，操作码同样是 `0x33`，区别在于 `funct7` 的最低位（第 25 位）为 1。例如 `mul x1, x2, x3` 的机器码是 `0x023100b3`，译码时看到 `funct7` 的这一位就知道是乘法。执行单元的延迟如下表。

| 指令 | 执行单元 | 占用的周期数 |
|---|---|---|
| `add`、`sub`、`addi`、`beq`、`jal`、`sw` | 整数 ALU，数量足够多 | 1 |
| `mul` | 乘法器，每个周期可以接收一条 | 4 |
| `lw` | 访存单元，每个周期可以接收一条 | 3 |

`lw` 要三个周期，是因为这里把地址计算和缓存命中时的访问合在一起算了。后面会反复用到的另一组参数是宽度：取指、重命名、发射、提交每个周期最多各处理 2 条指令。

译码之后，每条指令用一个结构体 `Uop` 表示。`x0` 恒为 0，永远不会构成相关，所以指令里用不到的寄存器编号都写成 0，后面判断相关时不必再区分“用到”与“没用到”：

```c
typedef enum { ALU, MUL, LW, SW, BEQ, JAL, CSR, MRET, TRAP } Kind;

typedef struct {  // 译码之后的一条指令
  Kind kind;
  uint32_t pc, inst;
  int rd, rs1, rs2;  // 目的寄存器与两个源寄存器的编号，不用时为 0
  int32_t imm;
  int bimm, sub;   // 第二个操作数是否为立即数，是否做减法
  int lat;         // 执行需要的周期数
  int pred;        // 取指时预测 beq 是否成立
  uint32_t cause;  // 异常原因，只对 TRAP 有意义
  long seq;        // 按取指顺序给每条动态指令编的号，错误路径上的也有编号
} Uop;
```

译码函数 `decode()` 与单周期处理器的控制存储器做的是同一件事，这里不再重复，只看新增的乘法：

```c
  case 0x33:  // add、sub、mul
    u.kind = BITS(inst, 25, 25) ? MUL : ALU;
    u.lat = u.kind == MUL ? LAT_MUL : LAT_ALU;
    u.rd = rd; u.rs1 = rs1; u.rs2 = rs2; u.sub = BITS(inst, 30, 30);
    break;
```

执行单元的计算也集中在一个函数里，对 `lw` 和 `sw` 它返回访存地址：

```c
static uint32_t result(const Uop *u, uint32_t a, uint32_t b) {
  uint32_t bb = u->bimm ? (uint32_t)u->imm : b;
  switch (u->kind) {
  case ALU: return u->sub ? a - bb : a + bb;
  case MUL: return a * b;
  case JAL: return u->pc + 4;   // jal 写回的是返回地址
  default:  return a + u->imm;  // lw、sw 的地址
  }
}
```

取指的方式沿用上一小节的“预测不跳转”略作改进：向后的 `beq`（循环的回跳）和 `jal` 预测成立，向前的 `beq` 预测不成立。预测器的改进见“分支预测与取指”小节，这里只需要一个固定的预测，用来产生一些错误的预测。每个周期最多取 2 条指令，遇到预测成立的分支就到此为止。

```c
static void fetch(void) {
  if (no_fetch) { no_fetch = 0; return; }
  for (int n = 0; n < WIDTH && fqn < FQSIZE && pc < prog_end; n++) {
    Uop u = decode(pc, imem[pc / 4]);
    u.seq = nseq++;
    u.pred = u.kind == JAL || (u.kind == BEQ && u.imm < 0);
    if (u.seq < MAXI) logged[u.seq] = u;
    mark(u.seq, 'F');
    fq[fqn++] = u;
    // 预测成立时，取指组到此为止，下个周期从目标处取
    if (u.pred) { pc = u.pc + u.imm; break; }
    pc += 4;
  }
}
```

最后，单周期处理器就是本小节的标准答案。`ref.c` 是上一小节带异常的单周期处理器加上乘法，每个阶段的核最终都必须得到与它完全相同的寄存器和内存。`test.py` 对每个阶段做这件事，并且用一个独立的计时模型检查周期数。

## 指令级并行

处理器能同时做多少件事，首先取决于程序本身有多少件事可以同时做。看下面这段程序，它是本小节反复使用的例子，称为 KERNEL。它做四件互不相关的事：取一个数，求平方，再加一个常数，每一件事都借用 `x1` 当临时寄存器；最后三条 `add` 把四个结果合在一起。

```python
KERNEL = [lw(10, 0, 0), mul(1, 10, 10), addi(2, 1, 1),
          lw(11, 4, 0), mul(1, 11, 11), addi(3, 1, 2),
          lw(12, 8, 0), mul(1, 12, 12), addi(4, 1, 3),
          lw(13, 12, 0), mul(1, 13, 13), addi(5, 1, 4),
          add(6, 2, 3), add(7, 4, 5), add(8, 6, 7)]
```

两条指令之间有一种关系叫数据相关：后一条指令要用到前一条指令算出的值，比如 `mul x1, x10, x10` 要用 `lw x10, 0(x0)` 取来的数，这叫真依赖，或者写后读（read after write，RAW）相关。真依赖是数据真的要从一条指令流到另一条，不可能绕开。把每条指令当成节点，真依赖当成有向边，得到依赖图。图中最长的路径叫关键路径，它的长度是执行延迟之和，不管处理器多宽，程序都不可能比它更快。指令条数除以关键路径的长度，就是这段程序的理想指令级并行度（instruction-level parallelism，ILP）。

![KERNEL 的依赖图，横条的起点是无限资源下最早的开始周期，长度是延迟。蓝色是一条关键路径，长 10 个周期。15 条指令的理想 ILP 是 1.5。](fig/ilp.svg){width=90%}

`ilp.py` 里的 `schedule()` 就是这样算的：每条指令最早能开始的周期，等于它所有源操作数的生产者开始的周期加上生产者的延迟的最大值，只考虑经过寄存器的相关，经过内存的相关留到 load/store 队列一步再讨论。

```python
def schedule(prog, false_deps=False):
    """给出每条指令最早的发射周期，只考虑经过寄存器的相关。只考虑真依赖（RAW）时，寄存器相当于有无穷多个；
    false_deps 为真时，再加上 WAW 与 WAR，也就是没有寄存器重命名的情形。"""
    lat = lambda j: LAT[decode(prog[j])[0]]              # 第 j 条指令的延迟
    start, writer, readers = [], {}, {}                  # 每个寄存器最近的写者，以及写者之后的读者
    for i, w in enumerate(prog):
        kind, rd, rs1, rs2 = decode(w)
        t = 0
        for r in (rs1, rs2):                             # RAW：等产生这个值的指令算完
            if r in writer: t = max(t, start[writer[r]] + lat(writer[r]))
        if false_deps and rd:
            if rd in writer: t = max(t, start[writer[rd]] + lat(writer[rd]))    # WAW
            for j in readers.get(rd, []): t = max(t, start[j])                  # WAR
        start.append(t)
        for r in (rs1, rs2): readers.setdefault(r, []).append(i)
        if rd: writer[rd] = i; readers[rd] = []
    return start
```

运行 `python3 ilp.py`，KERNEL 的关键路径是 10 个周期，理想 ILP 为 1.5。这个数字给出了后面各阶段的参照：一个无限宽、可以乱序、没有任何别的限制的处理器，最快能在 10 个周期里执行完这 15 条指令（再加上流水线首尾的几个周期）。后面各步的任务，就是看一台真实的、宽度只有 2 的处理器能逼近它多少。

## 第 1 步　双发射的顺序流水线

最直接的想法是把流水线加宽：每个周期取两条指令，译码之后一起发射到两条并行的执行通路上。发射（issue）指的是一条指令从译码之后的队列进入执行单元的那一刻。硬件上要加的是第二个发射槽，寄存器堆要有 4 个读口和 2 个写口，加上决定“这两条指令能不能一起发射”的发射逻辑。

![第 1 步在流水线里加入第二个发射槽和发射逻辑。](fig/dual.svg){width=90%}

发射逻辑要检查的条件并不多。指令仍然按程序顺序发射：只有最前面的一条能发射时，第二条才有机会。一条指令能发射，需要它的两个源寄存器都已经算出；它要写的目的寄存器没有尚未写回的更老的写入，否则两次写入会乱序；同一个周期里只有一条访存指令、一条乘法指令，因为只有一个访存单元和一个乘法器。第二条指令还不能依赖第一条，不过用下面的写法，这一条不用单独检查：模拟器用一个数组 `ready_at[r]` 记下每个寄存器的值最早在哪个周期可以被发射的指令使用，第一条指令发射时就把它的目的寄存器的 `ready_at` 改成未来的周期，第二条指令检查时自然发现它的源操作数不可用。真实硬件里，这一步要在译码级用比较器把两条指令的寄存器编号两两比较。

```c
  // 发射：只看窗口最前面的指令，必须按程序顺序，最多两条
  int nmem = 0, nmul = 0, issued = 0;
  while (issued < WIDTH && nwin > 0) {
    Uop *u = &win[0];
    // 源操作数还没有算出来
    if (ready_at[u->rs1] > cycle || ready_at[u->rs2] > cycle) break;
    if (ready_at[u->rd] > cycle) break;  // 上一个写同一寄存器的指令还没有写回
    if (is_mem(u) && nmem) break;  // 只有一个访存单元
    if (u->kind == MUL && nmul) break;  // 只有一个乘法器
    nmem += is_mem(u); nmul += u->kind == MUL;
    if (u->rd) ready_at[u->rd] = cycle + u->lat;
    fl[nfl++] = (Flight){ .u = *u, .t0 = cycle };
    mark(u->seq, 'I');
    memmove(win, win + 1, --nwin * sizeof win[0]);
    issued++;
  }
```

一条指令在发射之后的第一个周期读操作数并算出结果，在最后一个执行周期的下一个周期写回，写回之前它的结果就已经可以经旁路送给使用者，所以使用者可以在生产者最后一个执行周期那个周期发射。这与上一小节的前递是同一回事，只是不用再画出旁路网络。

在 KERNEL 上运行 `./dual -t`，可以看到每条指令每个周期所处的阶段，字母的含义见后面的“读懂流水线视图”一节。双发射顺序流水线用了 35 个周期；把 `WIDTH` 改成 1，也就是单发射的顺序流水线，需要 39 个周期，两者相差不多。

![双发射顺序流水线执行 KERNEL，共 35 个周期。](fig/trace-dual.svg){width=92%}

原因在图上很明显：`lw x11` 排在 `addi x2, x1, 1` 的后面，而 `addi x2, x1, 1` 要等 `mul` 算完，于是后面所有的指令，包括与它们毫不相干的 `lw`，全部在窗口里等着。顺序发射的流水线遇到长延迟指令，宽度再大也无济于事。

## 第 2 步　记分板

要让后面的指令绕过被卡住的那一条，发射就不能再只看队头。把译码之后的指令放进一个窗口，每个周期扫描整个窗口，只要一条指令的条件满足就发射它，不管它前面还有没有没发射的指令。这就是乱序发射。窗口里的每条指令能不能发射，要由一块叫记分板（scoreboard）的逻辑来判断；它得名于 1960 年代 CDC 6600 计算机上的同名机制。

乱序之后，两条指令的先后关系可能被改变，所以必须检查三种相关，才能保证结果不变。记分板的三条规则如下。如果一条指令要读的寄存器有更老的指令还没有算出（真依赖，RAW），它必须等。如果它要写的寄存器有更老的指令还没有写，两次写入会颠倒顺序（写后写，write after write，WAW），它也必须等。如果它要写的寄存器，更老的指令还没有读走，它一写就把旧值冲掉了（读后写，write after read，WAR），同样要等。在代码里，前两项既可能被已经发射、正在执行的指令挡住，由 `ready_at` 表示，也可能被窗口里更老的、还没发射的指令挡住，要逐条比较。另外两条保守的规则：不越过尚未发射的分支，因为这台机器没有办法撤销一条已经改写了寄存器的错误路径指令；访存指令仍然保持程序顺序，因为这里还没有检查地址是否相同。

![第 2 步的记分板：窗口里的每条指令都要通过 RAW、WAW、WAR 三项检查。图中是 KERNEL 在第 8 个周期的快照。](fig/score.svg){width=88%}

```c
  // 发射：扫描整个窗口，按程序顺序挑选可以发射的指令，最多两条
  int nmem = 0, nmul = 0, issued = 0;
  for (int i = 0; i < nwin && issued < WIDTH; ) {
    Uop *u = &win[i];
    // 源操作数是否已经算出（RAW），上一个写同一寄存器的指令是否已经写回（WAW）
    int ok = ready_at[u->rs1] <= cycle && ready_at[u->rs2] <= cycle &&
             ready_at[u->rd] <= cycle;
    for (int j = 0; j < i && ok; j++) {       // 再和窗口里更老、还没有发射的指令比较
      const Uop *o = &win[j];
      ok = !(o->rd && (o->rd == u->rs1 || o->rd == u->rs2))   // RAW
        && !(o->rd && o->rd == u->rd)                           // WAW
        && !(u->rd && (u->rd == o->rs1 || u->rd == o->rs2))    // WAR
        && o->kind != BEQ                                       // 不越过未发射的分支
        && !(is_mem(o) && is_mem(u));                           // 访存指令保持程序顺序
    }
    if (ok && is_mem(u) && nmem) ok = 0;       // 只有一个访存单元
    if (ok && u->kind == MUL && nmul) ok = 0;  // 只有一个乘法器
    if (!ok) { i++; continue; }
    nmem += is_mem(u); nmul += u->kind == MUL;
    if (u->rd) ready_at[u->rd] = cycle + u->lat;
    fl[nfl++] = (Flight){ .u = *u, .t0 = cycle };
    mark(u->seq, 'I');
    memmove(win + i, win + i + 1, (--nwin - i) * sizeof win[0]);
    issued++;
  }
```

相比第 1 步，改动只有这一段：循环不再只看 `win[0]`，而是扫描整个窗口，并多出对更老指令的检查。

![记分板执行 KERNEL，共 26 个周期。三条 lw 和后面的整数运算都绕过了被卡住的指令。](fig/trace-score.svg){width=92%}

周期数从 35 降到 26，四个 `lw` 都在前面几个周期发射了。但还是慢得不合理：四个 `mul` 排成了一条首尾相接的链，每一个都要等前一个的 `addi` 发射以后才能开始，尽管它们操作的数据毫不相干。

## 名字相关

这一点值得停下来看清楚。`mul x1, x11, x11` 并不需要前一组计算的任何结果，它只是碰巧也用 `x1` 当临时寄存器。它写 `x1`，会与前一组的 `mul x1, x10, x10` 构成写后写，还会与读取 `x1` 的 `addi x2, x1, 1` 构成读后写。这两种相关叫名字相关，也叫假依赖：数据并没有从一条指令流向另一条，限制它们的只是寄存器编号碰巧相同。

![左图是没有重命名时，红色虚线是假依赖，它们把两组互不相关的计算串了起来。右图把 x1 换成两个不同的物理寄存器之后，假依赖消失。](fig/false.svg){width=90%}

程序里寄存器编号只有 32 个，编译器必须不断重用它们，所以假依赖几乎处处存在。我们可以量一下它的代价：在 `ilp.py` 里把 WAW 与 WAR 也当成依赖，KERNEL 的关键路径从 10 个周期变成了 22 个周期，理想 ILP 从 1.5 降到 0.68。上一步的记分板实际用了 26 个周期，恰好是这个关键路径加上首尾的 4 个周期，也就是说，它几乎把假依赖的代价一分不少地付了。`test.py` 检查了这个等式。

解决的办法是消除名字相关的根源：既然是编号不够用，就让指令里的逻辑寄存器编号与真正存放数据的物理寄存器分开，每写一次就换一个新的物理寄存器。这就是寄存器重命名。

## 第 3 步　寄存器重命名

重命名需要三样东西。物理寄存器堆（physical register file）比逻辑寄存器多得多，这里是 64 个，`p0` 恒为 0，对应 `x0`。重命名表（register alias table，RAT）为每个逻辑寄存器记下它当前的值在哪个物理寄存器里。空闲表（free list）记着哪些物理寄存器还没有被占用，是一个先进先出的队列。

每条指令在重命名时做两件事。先用重命名表把源寄存器换成物理寄存器，这一步查的是旧映射，所以读到的总是最近一条写它的指令的结果；再给目的寄存器分配一个新的物理寄存器，把空闲表队头的编号取走，并改写重命名表。同一个周期里重命名的两条指令按先后顺序处理，第二条能看到第一条刚刚做出的改动，硬件上这要靠额外的比较器和旁路。

![第 3 步加入重命名表、物理寄存器堆和空闲表。mul x1, x11, x11 没有改写 p33，而是写了新的 p36。](fig/rename.svg){width=95%}

```c
// 重命名一条指令：先用旧映射查出源操作数，再为目的寄存器分配新的物理寄存器。
static void rename_inst(const Uop *u) {
  IQEntry e = { .u = *u, .ps1 = rat[u->rs1], .ps2 = rat[u->rs2] };
  if (u->rd) {
    e.pd = freelist[fl_head]; fl_head = (fl_head + 1) % NPHYS; fl_n--;
    ready[e.pd] = 0;
    rat[u->rd] = e.pd;
  }
  e.r1 = ready[e.ps1]; e.r2 = ready[e.ps2];
  iq[niq++] = e;
}
```

窗口也换了名字，叫发射队列（issue queue）。队列里的每个表项不再保存逻辑寄存器编号，而是两个源物理寄存器 `ps1`、`ps2`、目的物理寄存器 `pd`，以及两个源是否就绪的标志 `r1`、`r2`。记分板里的 WAW 和 WAR 检查全部消失了，因为两条指令即使原先写同一个逻辑寄存器，现在写的也是不同的物理寄存器，所以这台机器只剩下对 RAW 的检查，也就是看两个就绪标志。

有一点是这一步还做不到的：物理寄存器只出不进。一个物理寄存器什么时候可以还回空闲表，要等到不会再有指令读它，这需要知道指令的提交时刻，也就是下面的重排序缓冲。所以 `rename.c` 只能运行不含分支的直线程序，也不能超过 32 条写寄存器的指令。

## 第 4 步　发射队列的唤醒与选择

发射队列要在每个周期回答两个问题：哪些指令的操作数已经备齐了，以及在备齐的指令里选哪些去执行。前者叫唤醒（wakeup），后者叫选择（select）。

唤醒用的是广播。一条指令被选中发射之后，它的目的物理寄存器的编号会被送上一条总线，队列里每个表项都用这个编号与自己的两个源编号比较，相等就把对应的就绪标志置 1。为了让紧接着的使用者能在下一个周期发射，广播要比结果就绪早一个周期：延迟为 L 的指令，在被选中的那个周期之后再过 L-1 个周期的末尾广播。`lw` 的延迟是 3，所以广播发生在选中之后第 2 个周期的末尾，使用者在第 3 个周期被选中；整数运算延迟为 1，选中的这个周期结束时就广播，使用者下一个周期就能被选中，连续的相关指令因此可以一个周期接一个周期地执行。

```c
// 唤醒：一个物理寄存器的值就要算出时，把它的编号送给发射队列里所有的表项比较。
static void wakeup(int tag) {
  ready[tag] = 1;
  for (int i = 0; i < niq; i++) {
    if (iq[i].ps1 == tag) iq[i].r1 = 1;
    if (iq[i].ps2 == tag) iq[i].r2 = 1;
  }
}
```

选择则是在所有就绪的表项里，按从老到新的顺序挑最多两条。优先老的指令是一个简单而稳妥的策略，它不会让某条指令一直被后面的指令挤掉。资源限制也在这里检查：一个周期里只有一个访存单元和一个乘法器；访存指令还是保持程序顺序，原因同记分板。

![第 4 步的发射队列：就绪的表项参加选择，广播把标签送给所有表项的源标签比较。图中是 KERNEL 在第 7 个周期的快照。](fig/iq.svg){width=92%}

```c
  // 选择：从发射队列里按程序顺序挑出就绪的指令，最多两条
  int nmem = 0, nmul = 0, issued = 0, older_mem = 0;
  for (int i = 0; i < niq && issued < WIDTH; ) {
    IQEntry *e = &iq[i]; const Uop *u = &e->u;
    int ok = e->r1 && e->r2                       // 两个源操作数都已就绪
          && !(is_mem(u) && (nmem || older_mem))  // 一个访存单元，访存指令保持程序顺序
          && !(u->kind == MUL && nmul);           // 一个乘法器
    if (!ok) { older_mem |= is_mem(u); i++; continue; }
    nmem += is_mem(u); nmul += u->kind == MUL;
    wq[nwq++] = (Wake){ e->pd, cycle + u->lat - 1 };  // 结果就绪前一个周期广播
    fl[nfl++] = (Flight){ .u = e->u, .ps1 = e->ps1, .ps2 = e->ps2, .pd = e->pd,
                          .t0 = cycle };
    mark(u->seq, 'I');
    memmove(iq + i, iq + i + 1, (--niq - i) * sizeof iq[0]);
    issued++;
  }
```

![加上重命名和发射队列之后，KERNEL 只用 18 个周期。](fig/trace-rename.svg){width=92%}

结果是 18 个周期。四个 `mul` 现在一个接一个地进入乘法器，不再等待前一组的 `addi`。

## 读懂流水线视图

可以停下来看一下这种图是怎样画出来的，后面的图都用同一套画法。模拟器在每个周期里，每当一条指令进入某个阶段，就把这个阶段的字母记在“第几条指令、第几个周期”的格子里（`mark()`）。程序结束时，`show_trace()` 把所有格子打印出来：每一行是一条动态指令，每一列是一个周期。

```c
// 每行是一条动态指令，每列是一个周期。字母表示指令此刻所处的阶段：
// F 取指，R 重命名，I 发射，X 执行，W 写回，C 提交；点号表示在队列里等待，# 表示被冲刷。
void show_trace(void) {
  int n = nseq < MAXI ? nseq : MAXI, c1 = cycle < MAXC - 1 ? cycle : MAXC - 1;
  printf("%-22s", "");
  for (int c = 1; c <= c1; c++) putchar(c % 10 == 0 ? '0' + c / 10 % 10 : ' ');
  printf("\n%-22s", "cycle");
  for (int c = 1; c <= c1; c++) putchar('0' + c % 10);
  putchar('\n');
  for (int s = 0; s < n; s++) {
    int first = 0, last = 0;
    for (int c = 1; c <= c1; c++) if (tl[s][c]) { if (!first) first = c; last = c; }
    printf("%-22s", dis(&logged[s]));
    for (int c = 1; c <= c1; c++)
      putchar(tl[s][c] ? tl[s][c] : (c > first && c < last) ? '.' : ' ');
    putchar('\n');
  }
}
```

字母的含义是：F 取指，R 重命名（在没有重命名的阶段是译码），I 发射，X 执行，W 写回，C 提交；点号表示指令在队列里等待，# 表示它因分支预测错误或异常而被冲刷。一条指令发射之后的第一个执行周期读取操作数，所以两条相关的指令，发射的周期恰好相差生产者的延迟：`mul x1, x10, x10` 在第 6 个周期发射，延迟为 4，用到 `x1` 的 `addi x2, x1, 1` 就在第 10 个周期发射。

仔细看上面的图，可以读出三件事。第一，指令并不按程序顺序发射：`lw x12` 在第 6 个周期发射，而排在它前面的 `addi x2, x1, 1` 要等到第 10 个周期。第二，写回的顺序也乱了：`lw x12` 在第 10 个周期写回，`addi x2, x1, 1` 在第 12 个周期才写回。第三，这时寄存器堆里的内容已经不是程序员应该看到的样子了：程序在中途被打断的话，有的指令已经执行，有的还没有，而且已经执行的未必是前面的那些。要让乱序执行对程序员不可见，需要再加一个部件。

## 第 5 步　重排序缓冲与顺序提交

重排序缓冲（reorder buffer，ROB）是一个循环队列，每条指令在重命名时按程序顺序在队尾占一项，执行完成后把自己标成完成，但是指令只能从队头按顺序离开，这叫提交（commit）。指令执行时可以乱序，但对程序员可见的状态只在提交时更新，所以从程序员的角度看，指令仍然是按程序顺序一条一条完成的。

ROB 的每一项记着指令本身，它新分配的物理寄存器 `pd`，以及被它覆盖的旧映射 `pold`。一旦这条指令提交，旧映射所指向的物理寄存器不会再被任何更老的指令读到，就可以还回空闲表。这就解决了上一步遗留的问题。提交时更新的重命名表另存一份，叫 `arat`（architectural RAT），它描述的就是程序员能看到的寄存器状态。

![第 5 步加入重排序缓冲。图中是 KERNEL 在第 9 个周期结束时的状态：lw x11 已经完成，但它前面的 mul 还没有完成，所以不能提交。](fig/rob.svg){width=80%}

```c
typedef struct {  // 重排序缓冲的一个表项，每条在途的指令一项
  Uop u;
  int pd, pold;         // 新分配的物理寄存器，以及它覆盖掉的旧映射
  int done;             // 执行完毕，结果已经写回
  int wrong;            // 对 beq 来说，预测是否错误
  uint32_t next;        // 对 beq 来说，正确的下一条指令地址
  uint32_t addr, data;  // 对 sw 来说，要写的地址与数据，提交时才真正写内存
} RobEntry;
static RobEntry rob[ROBSIZE];  // 循环队列：rob_head 是最老的一条，新指令从队尾进入
static int rob_head, rob_n;
```

有了这样的机制，还有两件事可以放心去做。其一，`sw` 在提交时才真正写内存，在此之前只是把地址和数据记在 ROB 里。因为内存没有撤销的办法，错误路径上的 `sw` 绝不能写进去。其二，取指可以越过分支继续，包括一直取到预测错误的路径上去，因为错误路径上的指令永远不会提交，物理寄存器里写的错值只要丢掉就行。代价是 `lw` 现在要等更老的 `sw` 都已经提交以后才能发射，因为它读内存时，内存里必须已经有那些 `sw` 写的值，这一点会在第 8 步改进。

提交逻辑在每个周期的最前面：从队头开始，已经完成的指令依次提交，最多两条。提交时更新 `arat`、回收旧映射，`sw` 写内存。预测错误的分支在这一步比较特殊：它提交时，整个 ROB 里它后面的指令全部作废，重命名表恢复成 `arat`，空闲表按 `arat` 重新建立，取指从正确的地址重新开始，这个动作由 `flush_all()` 完成。

```c
  // 提交：从队头开始，已经写回的指令按程序顺序离开，最多两条
  for (int n = 0; n < WIDTH && rob_n > 0 && rob[rob_head].done; n++) {
    RobEntry *r = &rob[rob_head];
    if (r->u.kind == SW) DMEM(r->addr) = r->data;  // 内存只在提交时才被改写
    if (r->u.rd) { arat[r->u.rd] = r->pd; release(r->pold); }
    mark(r->u.seq, 'C'); retired++;
    rob_head = (rob_head + 1) % ROBSIZE; rob_n--;
    if (r->wrong) { flush_all(r->next); break; }  // 分支预测错误：它后面的指令全部作废
  }
```

![ROB 版本执行 KERNEL，共 19 个周期。蓝色是新加入的提交阶段 C。](fig/trace-rob.svg){width=92%}

比起上一步，周期数只多了一个，就是最后一条指令的提交。其余的指令提交是流水地发生的，没有成为瓶颈。在 KERNEL 上，从单发射的顺序流水线的 39 个周期到现在的 19 个周期，快了一倍多。`test.py` 同时检查了每个阶段在随机程序上的结果与参考机器完全一致，包括带有分支的程序。

## 第 6 步　分支误预测后的恢复

上一步用最简单的办法处理预测错误：等到出错的分支提交时，再把整个机器清空。这样做是正确的，但是慢：分支其实在执行时就知道自己预测错了，之后到提交的这段时间里，机器一直在白白处理错误路径上的指令，正确路径的取指却不能开始。

![提交时冲刷。第一轮循环里的 beq 在第 9 个周期执行时就已经发现预测错误，冲刷却要等到第 11 个周期它提交时才发生。图中只画了前 19 条动态指令。](fig/trace-branchy-rob.svg){width=92%}

更早的做法是在分支执行时立即恢复，难点在重命名表：错误路径上的指令已经改写了它。有两种办法恢复。一种是从 ROB 回滚，沿着 ROB 从队尾走回出错的分支，每走过一条指令就把它改写的重命名表项恢复成 `pold`，这种办法不需要额外的存储，但是要花多个周期走完。另一种是检查点（checkpoint）：每条分支在重命名时，把当时整个重命名表复制一份存起来，预测错误时一步就把重命名表恢复成这份副本。检查点用空间换时间，现代的乱序核大多如此。这里我们选检查点。

检查点除了重命名表，还要保存空闲表队头的位置。空闲表是个先进先出队列，错误路径上的指令从队头依次取走了一些物理寄存器，把队头指针退回检查点保存的位置，这些寄存器就重新回到空闲表里，而且不需要逐个归还。

![第 6 步：beq 重命名时保存检查点，预测错误时恢复重命名表和空闲表队头，并丢弃它之后的所有指令。](fig/ckpt.svg){width=92%}

```c
typedef struct {  // 检查点：beq 刚重命名完的时刻，重命名表和空闲表的状态
  int used;
  long seq;  // 保存它的那条 beq 的编号
  int rat[32];
  int fl_head;  // 空闲表的队头位置，恢复后从这里重新分配
} Ckpt;
static Ckpt ck[NCKPT];
```

检查点的数量有限，重命名遇到 `beq` 而没有空闲检查点时就停下。恢复函数在 `beq` 执行时调用，它做的是：恢复重命名表和空闲表队头，丢掉 ROB 里这条 `beq` 之后的所有表项，把发射队列、执行单元、广播队列、取指队列里属于这些错误路径指令的东西全部清掉，释放它们占用的检查点，并让取指重新开始。

```c
// 下标为 idx 的 beq 预测错误：恢复它的检查点，丢弃更年轻的所有指令，并从 newpc 重新取指。
static void recover(int idx, uint32_t newpc) {
  RobEntry *b = &rob[idx];
  long seq = b->u.seq;
  memcpy(rat, ck[b->ck].rat, sizeof rat);
  // 检查点之后分配出去的物理寄存器全部回到空闲表
  fl_n += (fl_head - ck[b->ck].fl_head + NPHYS) % NPHYS;
  fl_head = ck[b->ck].fl_head;
  // 重排序缓冲里只留下到这条 beq 为止的表项
  int keep = (idx - rob_head + ROBSIZE) % ROBSIZE + 1;
  for (int i = keep; i < rob_n; i++) mark(rob[(rob_head + i) % ROBSIZE].u.seq, '#');
  rob_n = keep;
  for (int i = 0; i < niq; ) if (iq[i].u.seq > seq) iq[i] = iq[--niq]; else i++;
  for (int i = 0; i < nfl; ) if (fl[i].u.seq > seq) fl[i] = fl[--nfl]; else i++;
  for (int i = 0; i < nwq; ) if (wq[i].seq > seq) wq[i] = wq[--nwq]; else i++;
  for (int k = 0; k < NCKPT; k++) if (ck[k].used && ck[k].seq > seq) ck[k].used = 0;
  for (int i = 0; i < fqn; i++) mark(fq[i].seq, '#');
  fqn = 0; pc = newpc; no_fetch = 1;
}
```

![检查点恢复。同一段程序里，beq 在第 9 个周期执行时就冲刷了错误路径上的指令，取指也随之更早地重新开始。](fig/trace-branchy-ckpt.svg){width=92%}

BRANCHY 程序数一个数组里有多少个元素不等于某个值，数据里每碰到一个相等的元素，向前的 `beq` 就成立，而静态预测认为它不成立，一共错了 6 次。提交时冲刷用了 74 个周期，检查点恢复用了 64 个周期，平均每次预测错误省了约 1.7 个周期。值得注意的是，提交时冲刷的 74 个周期甚至比双发射顺序流水线和记分板的 69 个周期还慢。这个循环里每次迭代都有一个依赖于刚读出的数据的分支，乱序核的流水线又更深，每次预测错误的代价更大，一旦预测错误频繁，乱序执行得到的好处就被抵消了。乱序执行对付的是长延迟，不是频繁的预测错误，后者要靠更好的预测器，见“分支预测与取指”小节。

## 第 7 步　精确异常

第 5 步有意把写内存推迟到提交，是为了让错误路径上的指令不留痕迹，这个办法对异常同样有效。异常（exception）指令执行中出现的意外，比如非法指令或 `ecall`。精确异常（precise exception）要求发生异常时，程序员看到的状态与顺序执行到这条指令时一模一样：它前面的指令都已经完成，它和它后面的指令都没有留下任何影响。顺序流水线要费心思保证这一点；乱序核里有了 ROB，做法变得很直接：异常指令不立即处理，只是在自己的 ROB 项上带一个标记，一直等到它成为队头，也就是它前面所有指令都已提交的时刻，才处理。

![第 7 步：非法指令成为队头时，才记下 mepc 与 mcause，冲刷 ROB 并转到处理程序。它后面的 sw 已经算出了地址和数据，但没有写内存。](fig/exc.svg){width=90%}

处理的过程与第 5 步里预测错误的分支提交时相同：保存 `mepc` 和 `mcause`，调用 `flush_all()` 冲刷所有尚未提交的指令，把重命名表恢复成 `arat`，取指跳到 `mtvec`。唯一的区别是异常指令自己也不提交。`csrrw` 和 `mret` 这两条指令也只能在队头执行：它们读写的控制状态寄存器没有重命名，不能被错误路径的指令改写，因此它们像异常指令一样不进发射队列，到队头时才执行，执行完立刻提交。

```c
  for (int n = 0; n < WIDTH && rob_n > 0; n++) {
    RobEntry *r = &rob[rob_head];
    if (!r->done && r->u.kind != CSR) break;
    if (r->u.kind == TRAP) {  // 异常指令到了队头：先前的指令都已提交，它后面的全部作废
      mepc = r->u.pc; mcause = r->u.cause;
      flush_all(mtvec);
      mark(r->u.seq, 'E');
      break;
    }
    // csrrw 在这里执行：更早的指令都已提交，所以它的源寄存器一定已经算出
    if (r->u.kind == CSR) {
      uint32_t *c = r->u.imm == 0x305 ? &mtvec : r->u.imm == 0x341 ? &mepc : &mcause;
      uint32_t old = *c;
      *c = prf[r->ps1];
      if (r->u.rd) { prf[r->pd] = old; wakeup(r->pd); }
    }
    if (r->u.kind == SW) DMEM(r->addr) = r->data;  // 内存只在提交时才被改写
    if (r->u.rd) { arat[r->u.rd] = r->pd; release(r->pold); }
    mark(r->u.seq, 'C'); retired++;
    rob_head = (rob_head + 1) % ROBSIZE; rob_n--;
    // mret 返回 mepc，后面顺序取来的指令作废
    if (r->u.kind == MRET) { flush_all(mepc); break; }
  }
```

![带异常的程序：非法指令的行以 E 结束，它后面的 sw 虽然已经执行完，仍然以 # 结束，没有改写内存。处理程序返回后，顺序取来的指令又被 mret 冲刷了一次。](fig/trace-exc.svg){width=92%}

`test.py` 里有一个专门的程序：非法指令后面紧跟着一条 `sw`，处理程序返回时把它跳过。如果 `sw` 在异常之前就改写了内存，`M[600]` 就会变成 9，测试检查它必须保持为 0。随机程序里也夹杂了 `ecall` 和非法指令，每次的结果都与参考机器一致。

## 第 8 步　load/store 队列

第 5 步让 `lw` 一直等到所有更老的 `sw` 都提交，这个限制太保守，也很昂贵：`sw` 的地址和数据常常早就算好了，却因为排在一条长延迟指令后面而迟迟不能提交，它后面所有的 `lw` 都得干等。图中的 FORWARD 程序就是这样，ROB 版本用了 19 个周期，反而比记分板版本的 13 个周期慢，因为记分板不需要等提交。

![ROB 版本（上）里，lw 要等 sw 提交；用 store 队列之后（下），lw 只要知道所有更老的 sw 的地址，就可以从队列里取到数据。](fig/trace-forward-rob.svg){width=88%}

改进的办法是把还没有提交的 `sw` 的地址与数据放进一个单独的队列，叫 store 队列。一条 `lw` 想发射，只需要所有更老的 `sw` 的地址都已经算出，不必等它们提交。它执行时，先把自己的地址与队列里每一个比它老的 `sw` 的地址比较，若有相同的，从其中最年轻的一条里直接取出数据，这叫前递（store-to-load forwarding），不相同才读内存。`sw` 仍然在提交时才从队头写进内存。load 队列的作用是记录在途的 `lw`，在内存相关预测失败时用来检查冲突，这里先不加。

![第 8 步加入 store 队列与前递通路。load 与队列里比它老的每一项比较地址，匹配的项里选最年轻的一条前递数据。](fig/lsq.svg){width=90%}

```c
// store 队列里比 seq 更老的 sw，地址是否都已经算出。
static int older_stores_known(long seq) {
  for (int i = 0; i < sq_n; i++) {
    const SQEntry *e = &sq[(sq_head + i) % SQSIZE];
    if (e->seq < seq && !e->valid) return 0;
  }
  return 1;
}
```

```c
// 在比 seq 更老的 sw 中，找最年轻的、写同一个字的那一条，把它的数据前递出来。
static int forward(long seq, uint32_t addr, uint32_t *data) {
  for (int i = sq_n - 1; i >= 0; i--) {
    const SQEntry *e = &sq[(sq_head + i) % SQSIZE];
    if (e->seq < seq && e->addr / 4 % 1024 == addr / 4 % 1024) {
      *data = e->data;
      return 1;
    }
  }
  return 0;
}
```

![有了 store 队列，lw 在 sw 提交之前就拿到了前递的数据，周期数从 19 降到 14，比记分板的 13 只多出最后一条指令的提交。](fig/trace-forward-lsq.svg){width=88%}

## 内存相关预测

store 队列版本仍然是保守的：`lw` 要等所有更老的 `sw` 的地址都算出来。可是 `sw` 的地址有时依赖一个长延迟的操作，比如先从内存里取一个指针，所以它的地址算得很晚，而绝大多数的时候，`lw` 与它的地址并不相同，等待是白白浪费。

更激进的做法是让 `lw` 不等，推测地发射，读内存，同时记下它的地址。以后 `sw` 的地址算出来时，与已经执行的、比它年轻的 `lw` 比较，如果发现相同，说明那条 `lw` 读到了错的值，必须把它和后面的指令冲刷掉，从 `lw` 重新取指执行。这样的错误和分支预测错误一样要付出冲刷的代价，所以要有一个预测器，判断哪些 `lw` 很可能与前面的 `sw` 冲突，让它们等，其余的则放心地投机。它的做法类似分支预测器：每次发现冲突就在一张小表里记下这条 `lw` 的地址；下次再取到它，就让它先等所有更老的 `sw`。这个预测器叫内存相关预测器（memory dependence predictor），Alpha 21264 中的 store-wait 位和后来的 store set 方法都属于这一类。这里不实现，只用图说明它的流程。

![内存相关预测。左图中没有预测器，lw 投机发射，被后来算出的 sw 地址证明读错，冲刷并重放；右图中预测器记住了这条 lw，下次让它等待。](fig/mdp.svg){width=92%}

## 一个真实的乱序核

把以上各步合起来，就得到了一台真实乱序核的骨架。下图是以伯克利的 BOOM 为代表画出的结构，国内的香山处理器的结构与它基本相同，只在细节上不同：前端有更复杂的多级分支预测器和取指目标队列；重命名阶段按指令类别分成整数、浮点等多套重命名表与空闲表；发射队列有三个，分别服务整数、访存和浮点，各自有自己的寄存器堆读口；访存路径上有 load 队列、store 队列和数据缓存，并带有内存相关预测；所有指令共用一个 ROB，按顺序提交。

![一个典型的开源乱序核的结构（以 BOOM 为例，只画主要部件）。分支误预测的反馈用红色画出。](fig/core.svg){width=95%}

规模上，我们的模拟器用 32 项的 ROB、16 项的发射队列、64 个物理寄存器和 4 个检查点，宽度只有 2。现代高性能核的这些数字要大得多，ROB 可以达到几百项，每个周期能处理六到八条指令。更大的窗口能看到更远的并行，但是它要求预测更准，访存系统也要跟得上，同时发射队列的唤醒与选择逻辑成了速度与功耗的瓶颈。

## 超长指令字与超前执行

超标量处理器靠硬件在运行时找并行，代价就是上面这些庞大的结构。另一条路线是让编译器来找：超长指令字（very long instruction word，VLIW）把几条编译器确认互不相关的操作拼成一个很长的指令字，处理器每个周期取一个指令字，里面各个操作的槽直接对应各个执行单元，硬件既不检查相关，也不需要重命名和发射队列，电路简单得多。它的问题是依赖编译器的预测：编译器必须在编译时知道每条指令的延迟，而缓存命中还是缺失在运行时才知道，找不到并行时只能在槽里填空操作，同一个程序也不能在不同宽度的机器上兼容地运行。Intel 的安腾（Itanium）和一些数字信号处理器（如 TI 的 C6000）使用这一路线，通用处理器领域乱序超标量赢了。

另一个想法叫超前执行（runahead execution）。当一次缓存缺失的 load 到达 ROB 队头，数据还没回来，ROB 会被填满，机器就此停顿。超前执行让机器此时保存一个检查点，假装这条 load 已经得到了一个无意义的值，继续往后执行，目的不是得到结果，而是让后面的 load 提前发出它们的缓存缺失请求，起到预取的作用。数据返回后，丢弃超前执行的全部结果，从检查点恢复，这时后面的 load 已经能命中缓存。这个办法用很少的硬件，就能在没有巨大 ROB 的情况下获得一部分大窗口的好处。

![左图是 VLIW 的指令字，右图是超前执行与普通乱序核的对比。](fig/vliw.svg){width=92%}

## 回顾

演进的每一步，都在前一步的基础上加入了一样东西，并且解决了前一步遗留的一个问题。下图是三个程序在各阶段的周期数。

![三个程序在各阶段的周期数，蓝色的是最新加入的那一步。越短越好。](fig/cmp.svg){width=95%}

在 KERNEL 上，每一步都在缩短时间：双发射让执行宽了一倍，记分板让指令绕过被卡住的指令，重命名与发射队列去掉了名字相关，最终比顺序的单发射流水线快一倍多；重排序缓冲多花了一个周期，但换来了精确的状态，使后面的恢复、异常成为可能。BRANCHY 与 FORWARD 则说明，每一步引入的机制也引入了新的代价，ROB 让 `lw` 变慢、让预测错误变贵，检查点和 store 队列分别把它们补了回来。乱序核整体上并不总是比简单的核更快，它是用硬件复杂度换来对长延迟的容忍。

## 参考来源

- David A. Patterson, John L. Hennessy,《Computer Organization and Design, RISC-V Edition》第 4 章 "The Processor"，其中的多发射与乱序执行一节
- John L. Hennessy, David A. Patterson,《Computer Architecture: A Quantitative Approach》第 3 章 "Instruction-Level Parallelism and Its Exploitation"，包括记分板、Tomasulo 算法、重排序缓冲和推测执行
- Onur Mutlu 等，ETH Zürich《Computer Architecture》课程：Out-of-Order Execution、Runahead Execution 相关讲义
- UC Berkeley CS152《Computer Architecture and Engineering》：Lecture "Complex Pipelines"、"Out-of-Order Execution"、"Physical Register Files"
- J. E. Thornton，《Design of a Computer: The Control Data 6600》，1970，记分板的原始描述
- R. M. Tomasulo, "An Efficient Algorithm for Exploiting Multiple Arithmetic Units", IBM Journal of Research and Development, 1967
- J. E. Smith, A. R. Pleszkun, "Implementing Precise Interrupts in Pipelined Processors", IEEE Transactions on Computers, 1988，重排序缓冲的来源
- K. C. Yeager, "The MIPS R10000 Superscalar Microprocessor", IEEE Micro, 1996，重命名表的检查点恢复
- R. E. Kessler, "The Alpha 21264 Microprocessor", IEEE Micro, 1999，store-wait 位与内存相关预测
- O. Mutlu, J. Stark, C. Wilkerson, Y. Patt, "Runahead Execution: An Alternative to Very Large Instruction Windows for Out-of-Order Processors", HPCA, 2003
- Jerry Zhao 等，"SonicBOOM: The 3rd Generation Berkeley Out-of-Order Machine", CARRV 2020
- Yinan Xu 等，"Towards Developing High Performance RISC-V Processors Using Agile Methodology", MICRO 2022，香山处理器

本小节的图均为本书自绘，源文件在 `fig/` 目录；代码在 `code/` 目录。
