# 超标量与乱序执行

## 程序里有多少可以并行的指令

<!-- 大纲 指令级并行 -->

::: {.并排 left=52%}
![](fig/ilp.svg){width=100%}

```python
    lat = lambda j: LAT[decode(prog[j])[0]]
    start, writer, readers = [], {}, {}
    for i, w in enumerate(prog):
        kind, rd, rs1, rs2 = decode(w)
        t = 0
        for r in (rs1, rs2):
            if r in writer: t = max(t, start[writer[r]] + lat(writer[r]))
        if false_deps and rd:
            if rd in writer: t = max(t, start[writer[rd]] + lat(writer[rd]))
            for j in readers.get(rd, []): t = max(t, start[j])
        start.append(t)
        for r in (rs1, rs2): readers.setdefault(r, []).append(i)
        if rd: writer[rd] = i; readers[rd] = []
    return start
```
:::

依赖图的关键路径决定了程序的最短执行时间，指令条数除以关键路径长度就是理想的指令级并行度。这个例子的关键路径长 10 个周期，理想并行度是 1.5。

## 每个周期发射两条指令

::: {.并排 left=55%}
![](fig/dual.svg){width=100%}

```c
  // 发射：只看窗口最前面的指令，必须按程序顺序，最多两条
  int nmem = 0, nmul = 0, issued = 0;
  while (issued < WIDTH && nwin > 0) {
    Uop *u = &win[0];
    // 源操作数还没有算出来
    if (ready_at[u->rs1] > cycle || ready_at[u->rs2] > cycle) break;
    if (ready_at[u->rd] > cycle) break;
    if (is_mem(u) && nmem) break;
    if (u->kind == MUL && nmul) break;
    nmem += is_mem(u); nmul += u->kind == MUL;
    if (u->rd) ready_at[u->rd] = cycle + u->lat;
    fl[nfl++] = (Flight){ .u = *u, .t0 = cycle };
    mark(u->seq, 'I');
    memmove(win, win + 1, --nwin * sizeof win[0]);
    issued++;
  }
```
:::

顺序发射的流水线加宽之后，每个周期最多发射窗口最前面的两条指令。一条长延迟指令的使用者排在队头时，后面互不相关的指令也只能等待。

## 记分板让指令绕过被卡住的指令

::: {.并排 left=48%}
![](fig/score.svg){width=100%}

```c
  // 发射：扫描整个窗口，按程序顺序挑选可以发射的指令，最多两条
  int nmem = 0, nmul = 0, issued = 0;
  for (int i = 0; i < nwin && issued < WIDTH; ) {
    Uop *u = &win[i];
    // 源操作数是否已经算出（RAW），上一个写同一寄存器的指令是否已经写回（WAW）
    int ok = ready_at[u->rs1] <= cycle && ready_at[u->rs2] <= cycle &&
             ready_at[u->rd] <= cycle;
    for (int j = 0; j < i && ok; j++) {
      const Uop *o = &win[j];
      ok = !(o->rd && (o->rd == u->rs1 || o->rd == u->rs2))
        && !(o->rd && o->rd == u->rd)
        && !(u->rd && (u->rd == o->rs1 || u->rd == o->rs2))
        && o->kind != BEQ
        && !(is_mem(o) && is_mem(u));
    }
    if (ok && is_mem(u) && nmem) ok = 0;
    if (ok && u->kind == MUL && nmul) ok = 0;
    if (!ok) { i++; continue; }
    nmem += is_mem(u); nmul += u->kind == MUL;
    if (u->rd) ready_at[u->rd] = cycle + u->lat;
    fl[nfl++] = (Flight){ .u = *u, .t0 = cycle };
    mark(u->seq, 'I');
    memmove(win + i, win + i + 1, (--nwin - i) * sizeof win[0]);
    issued++;
  }
```
:::

窗口里的指令只要通过 RAW、WAW、WAR 三项检查就可以发射，不必等前面的指令。这样周期数从 35 降到 26，但四个 mul 仍然被同一个寄存器 x1 串在一起。

## 寄存器重名带来的假依赖

![](fig/false.svg){width=82%}

WAW 与 WAR 只是因为两条指令用了同一个寄存器名字，数据并没有在它们之间流动。把假依赖也算进去，KERNEL 的关键路径从 10 个周期变成 22 个周期。

## 用物理寄存器消除假依赖

<!-- 大纲 乱序执行 -->

::: {.并排 left=52%}
![](fig/rename.svg){width=100%}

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
:::

每条指令先用重命名表查出源操作数，再从空闲表取一个新的物理寄存器作为目的寄存器，因此每个物理寄存器只被写一次，WAW 与 WAR 都不再出现。

## 发射队列的唤醒与选择

::: {.并排 left=48%}
![](fig/iq.svg){width=100%}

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

```c
  // 选择：从发射队列里按程序顺序挑出就绪的指令，最多两条
  int nmem = 0, nmul = 0, issued = 0, older_mem = 0;
  for (int i = 0; i < niq && issued < WIDTH; ) {
    IQEntry *e = &iq[i]; const Uop *u = &e->u;
    int ok = e->r1 && e->r2
          && !(is_mem(u) && (nmem || older_mem))
          && !(u->kind == MUL && nmul);
    if (!ok) { older_mem |= is_mem(u); i++; continue; }
    nmem += is_mem(u); nmul += u->kind == MUL;
    wq[nwq++] = (Wake){ e->pd, cycle + u->lat - 1 };
    fl[nfl++] = (Flight){ .u = e->u, .ps1 = e->ps1, .ps2 = e->ps2, .pd = e->pd,
                          .t0 = cycle };
    mark(u->seq, 'I');
    memmove(iq + i, iq + i + 1, (--niq - i) * sizeof iq[0]);
    issued++;
  }
```
:::

被选中的指令把目的物理寄存器的编号广播给队列里的所有表项，两个源都就绪的表项参加选择，每个周期按从老到新挑出最多两条。周期数降到 18。

## 乱序执行的过程

::: 上下
![](fig/trace-rename.svg){width=60%}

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
:::

模拟器逐周期记下每条指令所处的阶段，打印成流水线视图。指令不再按程序顺序发射，也不再按程序顺序写回。

## 重排序缓冲按序提交

<!-- 大纲 重排序与提交 -->

::: {.并排 left=45%}
![](fig/rob.svg){width=100%}

```c
typedef struct {
  Uop u;
  int pd, pold;
  int done;
  int wrong;
  uint32_t next;
  uint32_t addr, data;
} RobEntry;
static RobEntry rob[ROBSIZE];
static int rob_head, rob_n;
```

```c
  // 提交：从队头开始，已经写回的指令按程序顺序离开，最多两条
  for (int n = 0; n < WIDTH && rob_n > 0 && rob[rob_head].done; n++) {
    RobEntry *r = &rob[rob_head];
    if (r->u.kind == SW) DMEM(r->addr) = r->data;
    if (r->u.rd) { arat[r->u.rd] = r->pd; release(r->pold); }
    mark(r->u.seq, 'C'); retired++;
    rob_head = (rob_head + 1) % ROBSIZE; rob_n--;
    if (r->wrong) { flush_all(r->next); break; }
  }
```
:::

指令可以乱序完成，但只有队头的指令完成后才能提交，程序员可见的状态和内存只在提交时更新。提交还会把被覆盖的旧物理寄存器还给空闲表。

## 分支预测错误后恢复重命名表

::: {.并排 left=48%}
![](fig/ckpt.svg){width=100%}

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
:::

每条分支重命名时保存一份重命名表，预测错误时立即恢复。6 次预测错误，提交时冲刷用 74 个周期，检查点恢复用 64 个周期。

## 异常在队头才处理

::: {.并排 left=45%}
![](fig/exc.svg){width=100%}

```c
    if (r->u.kind == TRAP) {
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
```
:::

异常指令带着标记走到队头，此时前面的指令都已提交，后面的全部作废，所以程序员看到的状态是精确的。它后面的 sw 没有写内存，因为内存只在提交时改写。

## load 从 store 队列取数

<!-- 大纲 访存与其他路线 -->

::: {.并排 left=45%}
![](fig/lsq.svg){width=100%}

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
:::

sw 在提交前先放进 store 队列，lw 与比它老的各项比较地址并前递数据。FORWARD 程序因此从 19 个周期降到 14 个周期。

## 内存相关预测

![](fig/mdp.svg){width=88%}

让 lw 不等 sw 的地址就投机执行，冲突时冲刷并重放。预测器记住曾经冲突的 lw，让它们等待，其余的放心地并行。

## 一个真实的乱序核

![](fig/core.svg){width=48%}

BOOM 和香山的结构与前面各步一一对应，只是每个部件都更大、更复杂。

## 超长指令字与超前执行

![](fig/vliw.svg){width=92%}

超长指令字把找并行的任务交给编译器，硬件不再需要重命名和发射队列。超前执行在缓存缺失时继续往后执行，让后面的 load 提前预取。

## 各阶段的周期数

![](fig/cmp.svg){width=95%}

每一步机制都解决了一个问题，也带来新的代价。乱序执行换来的是对长延迟的容忍，而不是在所有程序上都更快。
