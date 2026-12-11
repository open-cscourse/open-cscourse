# 分支预测与取指

上一小节的最后一步（第 6 步）把分支留给了硬件：取指级不管有没有分支，一律顺序取下去，等分支在执行级确认成立，再把错误路径上的两条指令冲刷掉。这是最朴素的预测不跳转（predict not taken）。求和循环因此要 67 个周期，CPI 是 1.56，损失几乎全部来自每四条指令就有一次的跳转。

本小节让前端猜得更准，也猜得更早。仍然是同一台五级流水线，每一步只加入一样东西。起点是上一小节带精确异常的最终版本（`p5.c`），复制成本小节的 `code/b0.c`。先把“预测下一条指令的地址”做成流水线与预测器之间的接口，让预测器可以替换；然后依次实现静态预测、1 位预测器、2 位饱和计数器、利用全局历史的 gshare 和锦标赛预测器，用几个小程序测量准确率和对 CPI 的影响，TAGE 只讲思想；再在取指级加入分支目标缓冲（BTB），在译码级加入返回地址栈（RAS），解决“方向预测对了，目标地址却来得太晚”的问题；最后简述解耦的取指前端和谓词执行。

测试方式沿用上一小节：每个版本都要与单周期处理器的运行结果逐字相同，周期数要与独立的计时模型恰好相等。新增的是，预测器和前端各部件也各有一份独立写的 Python 实现，流水线报告的预测错误条数必须与它们一致。单周期处理器 `single.c` 取自上一小节带异常的版本，并同步增加了下一节说明的几条指令。

## 误预测的代价

先看代价有多大。设程序里控制转移指令（分支、`jal`、`jalr`）占全部指令的比例为 f，其中前端预测错误的比例为 m，每次预测错误要冲刷并损失 p 个周期。那么平均每条指令多花 f·m·p 个周期，CPI 约为 1 + f·m·p，再加上其他原因造成的停顿。五级流水线里 p 是 2。真实的处理器流水线更深，p 可以达到十几个周期，同样的 m 造成的损失就大得多，这是分支预测在现代处理器里不可或缺的原因。

要测量这个代价，需要比求和循环更像样的程序。上一小节的模拟器只有 `beq`，本小节补上 `bne`、`blt`、`bge`，并加入函数返回所需要的 `jalr`。四条条件分支指令的编码相同，只有 `funct3` 不同：

| 指令 | funct3 | 条件成立的时候 |
|---|---|---|
| `beq` | 000 | 两个寄存器相等 |
| `bne` | 001 | 两个寄存器不相等 |
| `blt` | 100 | 第一个寄存器小于第二个（有符号数） |
| `bge` | 101 | 第一个寄存器大于或等于第二个（有符号数） |

判断条件的函数放在 `machine.h` 里，单周期处理器和流水线共用：

```c
static inline int branch_cond(uint32_t f3, uint32_t a, uint32_t b) {
  int lt = (int32_t)a < (int32_t)b;
  return f3 == 0 ? a == b : f3 == 1 ? a != b : f3 == 4 ? lt : f3 == 5 ? !lt : 0;
}
```

`jalr`（jump and link register）是 I 型指令，操作码为 `0x67`。它把 `rs1` 的值加上立即数、再把最低位清零，作为跳转目标，同时把下一条指令的地址写进 `rd`。函数调用用 `jal x1, 目标`，把返回地址存进 `x1`（别名 `ra`）；函数返回用 `jalr x0, 0(x1)`，也就是跳到 `x1` 里的地址，并且丢掉本条指令的返回地址。汇编器里的伪指令 `call` 和 `ret` 就是这两条的简写。下面是汇编器新增的部分，以及控制存储器里 `jalr` 的一行（执行级算目标地址的方式和 `jal` 相同，只是第一个操作数从 PC 换成了 `rs1`）：

```python
bne  = lambda a, b, off: B(off, b, a, 1, 0x63)
blt  = lambda a, b, off: B(off, b, a, 4, 0x63)
bge  = lambda a, b, off: B(off, b, a, 5, 0x63)
jalr = lambda rd, a, imm: I(imm, a, 0, rd, 0x67)
```

```c
  [0x67] = { 1, 0, IMM_I, 0, 1, ALU_ADD,   0, 1, WB_PC4, 0, 1 },  // jalr
```

`asm.py` 里还新增了一个带标号和 `call`、`ret` 等伪指令的文本汇编器 `assemble`，测试程序因此可以直接写成汇编。第一个程序是嵌套循环，外层循环 30 次，每次内层循环 4 趟。

```python
NEST = assemble("""
        addi s0, zero, 0         # 外层计数
        addi s1, zero, 30
        addi s2, zero, 0         # 累加和
outer:  addi t0, zero, 0         # 内层计数
        addi t1, zero, 4
inner:  add  s2, s2, t0
        addi t0, t0, 1
        blt  t0, t1, inner       # 内层回跳
        addi s0, s0, 1
        blt  s0, s1, outer       # 外层回跳
        sw   s2, 512(zero)
""")
```

现在要让流水线有一个清楚的“预测”概念。上一小节的执行级在分支成立时直接改写 PC 并冲刷。这里换成一种更一般的写法：前端为每条指令预测出下一条指令的地址 `pnext`，随指令一起送往执行级；执行级算出真正的下一个地址 `next`，只要两者不同，就冲刷并从 `next` 重新取指。这样，无论预测的是分支方向、`jal` 的目标还是返回地址，执行级的核对都是同一段代码。第 0 步（`b0.c`）里前端还没有任何智慧，`pnext` 总是 `pc + 4`：

```c
typedef struct {
  int live; uint32_t pc, ra, rb, imm; Ctrl c; int sub; uint32_t rd, rs1, rs2;
  uint32_t cause; int sysop; uint32_t csr; uint32_t f3, pnext;
} IDEX;
```

```c
  int taken = d.c.jump || (d.c.branch && branch_cond(d.f3, ra, rb));
  uint32_t next = taken ? (alu & ~1u) : d.pc + 4;   // 这条指令真正的下一个地址
  int miss = d.live && next != d.pnext;             // 前端预测错了，要冲刷
  if (d.live && !wbflush && (d.c.branch || d.c.jump)) { ncontrol++; nmiss += miss; }
```

```c
  if (stall || miss) idex = (IDEX){0};            // 停顿或冲刷时，向 EX 级送一个气泡
  else idex = (IDEX){ f.live, f.pc, x[rs1], x[rs2], imm, c, sub, rd, rs1, rs2,
                      cause, sysop, csr, f3, f.pc + 4 };

  // IF：一直顺序取指，即预测每条指令的下一条都是 pc + 4；EX 级发现预测错了，
  // 就把已经取进来的两条指令冲刷掉，从真正的下一个地址重新取指。
  // 停顿时 IF/ID 和 PC 都保持不变，下个周期重新译码同一条指令。
  if (miss) { ifid = (IFID){0}; pc = next; }
  else if (!stall) { ifid = (IFID){ 1, pc, imem[pc / 4] }; pc = pc + 4; }
```

![前端逐步演变的第 0 步。每条指令带着预测的下一个地址 pnext 走到执行级，执行级算出真正的 next，二者不同就冲刷并改写 PC。蓝色是这一步新加的部分。](fig/front-0.svg){width=100%}

这样的前端把每一次成立的跳转都当成预测错误，每次损失两个周期：

![不预测时每次跳转的损失。分支在执行级才知道成立，已经取进来的两条指令作废。](fig/timeline-miss.svg){width=70%}

用本小节的计时模型，可以把一个程序的总周期数拆成四项（程序里的数据用 `M地址=值` 的参数交给模拟器）：每条指令一个周期，流水线填充的 4 个周期，load-use 的停顿，以及每次预测错误损失的周期：

```python
def cpi_model(n, stalls, miss, penalty=2):
    """n 条指令的程序：每条指令一个周期，加上流水线填充的 4 个周期、load-use 的停顿，
    以及每次预测错误损失的 penalty 个周期。"""
    return (n + 4 + stalls + penalty * miss) / n
```

四个测试程序在第 0 步的机器上跑出的 CPI 如下，`test.py` 检查了上面的拆分与模拟器的周期数恰好相符。

| 程序 | 说明 | 指令条数 | 控制转移 | 预测错误 | 周期数 | CPI |
|---|---|---|---|---|---|---|
| NEST | 嵌套循环 | 484 | 150 | 119 | 726 | 1.500 |
| CORR | 相关的分支 | 3150 | 1600 | 855 | 5264 | 1.671 |
| SORT | 冒泡排序 | 1281 | 465 | 395 | 2300 | 1.795 |
| CALLS | 函数调用 | 1447 | 461 | 360 | 2171 | 1.500 |

CORR、SORT 和 CALLS 三个程序留到用到时再给出。要降低这些 CPI，只能让 m 变小，或者让 p 变小，后面的各步分别在这两个方向上努力。

## 把预测器做成可替换的模块

预测一条分支，最需要的信息是它的地址 `pc`，其次是跳转的目标地址（用来判断是向前还是向后跳），预测之后还要能被真实结果训练。这三点决定了预测器的接口只有两个函数：

```c
typedef struct {
  const char *name;
  // 询问分支指令（地址为 pc，跳转目标为 target）是否会跳转：返回 1 表示预测跳转。
  int (*predict)(uint32_t pc, uint32_t target);
  // 分支的真实结果 taken 确定之后，用它训练预测器。
  void (*update)(uint32_t pc, int taken);
} Predictor;
```

预测器看不到流水线，流水线也不关心预测器的内部。`bp_select` 按名字选一个预测器，`main.c` 接受 `bp=名字` 参数，因此同一个模拟器可以不重新编译就换用不同的预测器。

预测放在哪一级呢？取指级刚拿到 `pc`，还不知道这条指令是不是分支，更不知道它的目标。译码级已经知道这是一条条件分支，并且可以用加法器算出 `pc + imm`。所以第 1 步（`b1.c`）把预测放在译码级：预测跳转时，译码级把 PC 改成目标，刚刚在取指级取进来的那一条指令作废，只损失一个周期，而不是等到执行级的两个周期。`jal` 的目标在译码级也是已知的，同样可以提前跳转。`jalr` 要等寄存器读出来，仍然只能顺序取下去。

```c
  // 预测：每条指令只在真正离开译码级的那个周期预测一次，停顿或被冲刷时不预测。
  // 条件分支问预测器，jal 的目标已经在手，jalr 要等执行级读出寄存器才知道，只好顺序取下去。
  uint32_t guess = f.pc + 4, pnext = guess;
  int go = f.live && !cause && !stall && !miss && !wbflush;
  if (go && c.branch) pnext = bp->predict(f.pc, f.pc + imm) ? f.pc + imm : guess;
  if (go && c.jump && c.asel) pnext = f.pc + imm;
  int redirect = pnext != guess;                  // 译码级改变了取指的方向
```

```c
  if (miss) { ifid = (IFID){0}; pc = next; }
  else if (redirect) { ifid = (IFID){0}; pc = pnext; }
  else if (!stall) { ifid = (IFID){ 1, pc, imem[pc / 4] }; pc = pc + 4; }
```

![第 1 步在译码级加入预测器。预测器在译码级被查询，在执行级确认之后被训练。](fig/front-1.svg){width=100%}

现在一条控制转移指令有三种结局：预测不跳转而且正确，没有损失；预测跳转而且正确，译码级给出目标，损失一个周期；预测错误，执行级发现，损失两个周期。

![前端造成的三种损失。预测对了但跳转的指令，要等译码级算出目标才能改变取指方向。](fig/timeline-cases.svg){width=70%}

训练的时机在执行级，也就是分支确认之后：

```c
  if (d.live && !wbflush && d.c.branch)             // 分支确认之后，用真实的结果训练预测器
    bp->update(d.pc, taken);
```

这里有一个细节：预测发生在分支离开译码级的那个周期，训练发生在下一个周期，那时紧随其后的分支正在译码。由于模拟器每个周期先处理执行级、后处理译码级，后一条分支查询预测器时，已经看到前一条训练之后的状态；又因为停顿和被冲刷的周期里不做预测，错误路径上的分支从不查询预测器。结果是，预测器在流水线里经历的“查询、训练”序列，与按程序顺序逐条处理分支记录完全一样。

这使我们可以把预测器单独拿出来评测。`bpsim.c` 读入程序实际执行的分支记录（分支地址、目标地址和是否跳转），逐条调用同样的 `predict` 与 `update`，统计预测错误的条数。`test.py` 里另有一份独立写的 Python 版预测器，三者给出的错误条数完全相同：

```c
  while (scanf("%u %u %u", &pc, &target, &taken) == 3) {
    n++;
    miss += bp->predict(pc, target) != (int)taken;
    bp->update(pc, (int)taken);
  }
```

于是比较预测器时，既可以只看分支记录的准确率，也可以看放进流水线之后的 CPI。

## 静态预测

最简单的预测器不看历史，只看分支本身。总是预测不跳转就是第 0 步的做法。另一种是向后跳转预测跳转、向前跳转预测不跳转（backward taken, forward not taken，BTFN）。依据是程序员写的循环：循环末尾的分支向后跳，绝大多数时候成立；而向前的分支多半用来跳过很少执行的特殊情况。

```c
// 静态预测：不看历史，只看分支本身。
static int never_predict(UNUSED uint32_t pc, UNUSED uint32_t target) { return 0; }
static int btfn_predict(uint32_t pc, uint32_t target) { return target < pc; }   // 向后跳转
static void no_update(UNUSED uint32_t pc, UNUSED int taken) {}
```

这两个预测器的 `update` 什么也不做。在四个程序上（以下的准确率都只就条件分支而言），向后跳转预测跳转的准确率分别是 79.3%、71.4%、59.8% 和 85.0%，总不跳转是 20.7%、46.6%、15.1% 和 72.1%。嵌套循环是向后跳转的天下，BTFN 只在每趟循环的退出时错一次；但是静态预测改变不了预测错误的那些分支。第二个测试程序是对 16 个随机数做冒泡排序，里面比较相邻两个数的 `bge` 是否成立取决于数据，同一个地址上有时成立有时不成立，两种静态预测都只能猜对一部分。

```python
SORT = assemble("""
        addi s1, zero, 1024
        addi s2, zero, 1084      # 比较的下标上限，共 15 对
        addi s3, zero, 15        # 趟数
pass:   addi s0, s1, 0
inner:  lw   t0, 0(s0)
        lw   t1, 4(s0)
        bge  t1, t0, noswap      # 已经有序就不交换
        sw   t1, 0(s0)
        sw   t0, 4(s0)
noswap: addi s0, s0, 4
        bne  s0, s2, inner
        addi s3, s3, -1
        bne  s3, zero, pass
""")
```

要预测这样的分支，必须记住它过去的行为。

## 1 位预测器

最直接的记忆方式，是记住这条分支上一次的结果，预测它这次也一样。预测器里有一张表，用分支地址的低位做下标，每项一位。表里有 256 项，下标取 `pc` 的第 9 到第 2 位（最低两位总是 0）。两条分支的地址低位相同时会共用一项，这叫冲突（aliasing）；我们的程序很短，不会发生。

![1 位预测器的表。每项一位，记住这条分支上一次是否跳转。](fig/table1bit.svg){width=75%}

```c
// 1 位预测器：每个下标一位，记住这条分支上一次是否跳转。
static uint8_t last[N];
static int one_predict(uint32_t pc, UNUSED uint32_t target) { return last[IDX(pc)]; }
static void one_update(uint32_t pc, int taken) { last[IDX(pc)] = taken; }
```

在嵌套循环上它的表现不好，准确率只有 58.7%，低于 BTFN。原因是循环的退出：内层循环每次执行 4 趟，结果依次是跳转、跳转、跳转、不跳转。1 位预测器在退出时错一次，并把表项改成“不跳转”，于是下一次进入循环的第一趟又错一次，每个内层循环错两次，再加上外层分支的两次，一共 62 次，而 BTFN 只错 31 次。

## 2 位饱和计数器

问题出在一次反常的结果就推翻了全部历史。2 位饱和计数器（two-bit saturating counter）让预测有一点惯性：每项是一个 0 到 3 的计数器，跳转时加一、不跳转时减一，到 0 和 3 为止不再变化；计数器为 2 或 3 时预测跳转，为 0 或 1 时预测不跳转。一个常年跳转的分支，偶尔遇到一次不跳转，计数器从 3 降到 2，仍然预测跳转。

![2 位饱和计数器的状态图。要连续两次反常的结果，预测才会改变。](fig/fsm2bit.svg){width=80%}

```c
// 2 位饱和计数器：0、1 预测不跳转，2、3 预测跳转；跳转加一，不跳转减一，到 0 和 3 为止。
static uint8_t ctr[N];                          // 初值为 0，相当于强不跳转
static int two_predict(uint32_t pc, UNUSED uint32_t target) { return ctr[IDX(pc)] >= 2; }
static void bump(uint8_t *c, int taken) {
  if (taken) { if (*c < 3) (*c)++; }
  else if (*c > 0) (*c)--;
}
static void two_update(uint32_t pc, int taken) { bump(&ctr[IDX(pc)], taken); }
```

嵌套循环上预测错误降到 35 次，准确率 76.7%：每个内层循环只在退出时错一次，再加上开头热身的几次。在冒泡排序上，它的准确率是 84.9%，也高于 1 位预测器的 79.1%。`test.py` 断言了这个排序：在全部四个程序上 2 位计数器不比 1 位预测器差，在嵌套循环上高出十个百分点以上。但 2 位计数器仍然只看这条分支自己的历史，下面的程序会暴露这个短板。

## 分支之间的相关性

第二个测试程序对数组里的 400 个随机数各做三次判断，前两次判断的是同一个条件：

```python
CORR = assemble("""
        addi s0, zero, 1024      # 数组首地址
        addi s1, s0, 1600        # 数组末尾，共 400 个元素
        addi s2, zero, 0
        addi t3, zero, 50
        addi t4, zero, 90
loop:   lw   t0, 0(s0)
        bge  t0, t3, skip1       # 分支一：a >= 50 时跳过
        addi s2, s2, 1
skip1:  bge  t0, t3, skip2       # 分支二：条件与分支一相同
        addi s2, s2, 2
skip2:  bge  t0, t4, skip3       # 分支三：a >= 90 时跳过
        addi s2, s2, 4
skip3:  addi s0, s0, 4
        bne  s0, s1, loop        # 循环的回跳
        sw   s2, 512(zero)
""")
```

![相关的分支。分支二与分支一判断同一个条件，它的结果总是与同一轮里分支一的结果相同，但单看分支二自己的历史，看不出任何规律。](fig/corr.svg){width=85%}

分支一取决于随机数，只能猜对一半，这没有办法。但分支二在分支一结果出来之后就已经确定了，本来可以百分之百猜对。2 位计数器只看分支二自己的过去，而它自己的结果序列也是随机的，只猜对 49%。分支一的结果恰好是最近的一条分支的结果，也就是全局历史里最新的一位。分支之间存在这样的相关性（correlation）时，预测器应当把最近若干次分支的结果也作为预测的依据。

## 全局历史与 gshare

全局历史（global history）是一个移位寄存器：每当一条分支确认，就把它的结果（1 表示跳转）从最低位移进去，最老的一位移出去。把这几位历史作为索引的一部分，同一条分支在不同历史下就会使用不同的计数器。gshare 的做法是把历史与 `pc` 的低位按位异或，得到计数器表的下标：

![gshare。全局历史与 pc 的低位异或得到下标，计数器表与 2 位计数器的相同。](fig/gshare.svg){width=85%}

```c
// gshare：把最近 HBITS 次分支的结果（全局历史）与 pc 异或，得到计数器的下标。
#define HBITS 5
static uint8_t gctr[N];
static uint32_t ghist;                          // 最低位是最近一次分支的结果，1 表示跳转
static uint32_t gidx(uint32_t pc) { return (IDX(pc) ^ ghist) % N; }
static int gshare_predict(uint32_t pc, UNUSED uint32_t target) { return gctr[gidx(pc)] >= 2; }
static void gshare_update(uint32_t pc, int taken) {
  bump(&gctr[gidx(pc)], taken);
  ghist = ((ghist << 1) | (uint32_t)taken) & ((1u << HBITS) - 1);   // 先用旧历史定位计数器，再移入新结果
}
```

历史长度 `HBITS` 取 5。更新时必须先用旧的历史找到要训练的计数器，再把新结果移进历史，否则训练的就不是预测用过的那个计数器。

测量分支二单独的准确率：2 位计数器 49.0%，gshare 98.0%。四个程序整体上，gshare 在嵌套循环上达到 91.3%，因为内层循环“跳转三次、不跳转一次”的节奏正好落在 5 位历史能够容纳的范围里；在函数调用程序里，递归函数 `sumto` 开头的 `beq` 每次调用依次是不成立五次、成立一次，全局历史同样认得出这个节奏，准确率达到 96.4%。`test.py` 检查了在这三个程序上 gshare 比 2 位计数器至少高出五个百分点，以及分支二的两个准确率。

gshare 也有代价。冒泡排序里的比较结果是随机的，历史里没有有用的信息，反而把同一条分支分散到许多计数器上，每个计数器都要从头训练，准确率 81.9%，比 2 位计数器的 84.9% 还低。没有哪种预测器在所有程序上都最好。

## 锦标赛预测器

既然不同的分支适合不同的预测器，就让两个预测器同时工作，再用一个选择器（chooser）决定在每条分支上听谁的。选择器本身也是一张 2 位计数器表，用 `pc` 做下标：计数器偏向 gshare 时用 gshare，否则用简单的 2 位计数器。训练的规则是，只有当两个预测器的结果不同时，选择器才向预测对的一方靠拢；两者一样的时候，听谁的都无所谓，没有什么可学的。

![锦标赛预测器。两个预测器各自给出预测，选择器按分支的地址决定听哪一个。](fig/tournament.svg){width=80%}

```c
// 锦标赛预测器：2 位计数器与 gshare 各自预测，再由选择器表按 pc 决定听谁的。
static uint8_t choose[N];                       // 2、3 表示这条分支上 gshare 更可靠
static int tour_predict(uint32_t pc, uint32_t target) {
  return choose[IDX(pc)] >= 2 ? gshare_predict(pc, target) : two_predict(pc, target);
}
static void tour_update(uint32_t pc, int taken) {
  int a = two_predict(pc, 0), b = gshare_predict(pc, 0);
  if (a != b) bump(&choose[IDX(pc)], b == taken);   // 只有两者不一致时，选择器才学到东西
  two_update(pc, taken);
  gshare_update(pc, taken);
}
```

锦标赛预测器（tournament predictor）是 Alpha 21264 采用的设计。在我们的四个程序上，它的准确率是 94.0%、83.4%、85.4% 和 95.0%：不比 2 位计数器差，也不比 gshare 低超过两个百分点，在冒泡排序上还回到了 2 位计数器的水平。`test.py` 里断言的正是这两点。它的代价是两倍的存储，还要有一个选择器。

## TAGE 的思想

锦标赛预测器只在两个预测器之间选择。一条分支究竟需要多长的历史，每条分支各不相同：有的看一两位就够了，有的需要几十位才能认出规律；历史越长，需要训练的上下文越多，学得越慢，也越容易被无关的分支稀释。TAGE（TAgged GEometric history length）的思路是同时备好多张表，每张表使用的历史长度成几何级数增长，例如 4、8、16、32，再加一张只看 `pc` 的基础表。除基础表外，每张表的项都带有标记（tag），用 `pc` 和对应长度的历史一起算出，只有标记吻合才算命中。

![TAGE 的结构。每张表用不同长度的历史算出下标和标记，标记吻合的表里历史最长的那张给出最终的预测。](fig/tage.svg){width=85%}

预测时，取标记吻合的表中历史最长的那张的结果，没有哪张吻合就用基础表。训练时，如果预测错了，就尝试在比提供预测的那张表更长的表里分配一个新项。这样，简单的分支停留在短历史的表里，复杂的分支逐步升级到长历史的表里，每条分支自己决定需要多长的历史。计数器、有用位和替换的细节比较多，这里不再展开，参考来源里列出了原始论文。现代高性能处理器的分支预测器几乎都是 TAGE 的变体。

## 分支目标缓冲

方向预测得再准，只要预测跳转，译码级给出目标之前取指级已经多取了一条指令，每次跳转还是损失一个周期。若要把这一个周期也省下来，取指级自己就必须在不知道指令内容的情况下，知道“这个地址上的指令会跳转，而且目标是某某”。办法是把以前跳转过的指令记下来：分支目标缓冲（branch target buffer，BTB）是一张以取指地址 `pc` 为下标的小表，每项记着标记（完整的指令地址）和上一次跳转的目标。取指级拿 `pc` 查表，命中就直接从记录的目标取下一条指令。

![分支目标缓冲。取指地址的低位选出一项，标记吻合才算命中，命中时下一个 pc 取记录的目标。](fig/btb.svg){width=85%}

BTB 只记录跳转过的控制转移指令，`jal`、`jalr` 和成立的分支都在内。第 2 步（`b2.c`）的 BTB 有 16 项，直接映射。取指级命中时，把目标记在 IF/ID 的 `steer` 与 `stgt` 里；译码级预测之后，如果结果与取指级已经取的方向一致，就什么都不用做，否则纠正：

```c
// 分支目标缓冲（BTB）：直接映射，以指令地址的低位做下标，用完整的指令地址做标记。
// 里面只记录跳转过的控制转移指令和它们上一次跳转的目标。
#define BTB_N 16
typedef struct { int valid; uint32_t tag, target; } BTBEntry;
static BTBEntry btb[BTB_N];
```

```c
  if (d.live && !wbflush && taken)                  // 跳转过的指令登记到 BTB，覆盖同一下标的旧项
    btb[d.pc / 4 % BTB_N] = (BTBEntry){ 1, d.pc, next };
```

```c
  uint32_t guess = f.steer ? f.stgt : f.pc + 4, pnext = guess;   // guess 是取指级已经在取的方向
  int go = f.live && !cause && !stall && !miss && !wbflush;
  if (go && c.branch) pnext = bp->predict(f.pc, f.pc + imm) ? f.pc + imm : f.pc + 4;
  if (go && c.jump && c.asel) pnext = f.pc + imm;
  int redirect = pnext != guess;                  // 译码级纠正了取指级的方向
```

```c
  // IF：查 BTB，命中就直接从记录的目标取指；没有命中就顺序取指。
  // 译码级纠正了方向时，刚取进来的那条指令作废，下个周期从预测的目标取指；
  // 执行级发现预测错了，就把已经取进来的两条指令冲刷掉，从真正的下一个地址重新取指。
  // 停顿时 IF/ID 和 PC 都保持不变，下个周期重新译码同一条指令。
  if (miss) { ifid = (IFID){0}; pc = next; }
  else if (redirect) { ifid = (IFID){0}; pc = pnext; }
  else if (!stall) {
    BTBEntry h = btb[pc / 4 % BTB_N];
    int hit = h.valid && h.tag == pc;
    ifid = (IFID){ 1, pc, imem[pc / 4], hit, h.target };
    pc = hit ? h.target : pc + 4;
  }
```

译码级的方向预测器仍然在那里，位置和训练的时机与第 1 步完全相同，所以条件分支和 `jal` 的预测错误次数一点没变，BTB 只影响损失一个周期的那一类情形。BTB 不能代替方向预测器：BTB 命中说明这条指令以前跳转过，但这次是否跳转要由方向预测器决定，若方向预测器预测不跳转，译码级就要把取指方向纠正回 `pc + 4`，还是损失一个周期。

![第 2 步在取指级加入 BTB。命中时取指级直接改变方向，译码级的预测器只负责核对和纠正。](fig/front-2.svg){width=100%}

![BTB 命中时，预测跳转而且正确的分支没有损失；没有命中时要等译码级。](fig/timeline-btb.svg){width=70%}

在嵌套循环上，第 1 步的 gshare 有 13 次预测错误（各损失两个周期）和 107 次预测跳转正确但损失一个周期的情形，共 621 个周期。加入 BTB 之后，损失一个周期的情形降到 30 次，周期数降到 544，CPI 从 1.283 降到 1.124。剩下的 30 次全部是内层循环的退出：BTB 里记着这条回跳分支，取指级照着取了目标，而 gshare 这次正确地预测了不跳转，译码级只能把方向纠正回来。

## 返回地址栈

`jalr` 的目标要读寄存器才知道，BTB 虽然能记下它上一次跳到哪里，但对函数返回没有用：同一个函数被不同的地方调用，同一条 `ret` 指令每次返回的地方都不一样。第三个测试程序里，`double` 在主循环的两个地方被调用，BTB 记住的永远是上一次的调用点，160 次返回里有 80 次预测错误，这是这一类指令最典型的失败。

```python
CALLS_SRC = """
        addi sp, zero, 1900
        addi s0, zero, 0
        addi s1, zero, 20
        addi s2, zero, 0
loop:   addi a0, zero, 3
        call double              # 调用点一
        add  s2, s2, a0
        addi a0, zero, 5
        call double              # 调用点二
        add  s2, s2, a0
        addi a0, zero, 5
        call sumto
        add  s2, s2, a0
        addi s0, s0, 1
        blt  s0, s1, loop
        sw   s2, 512(zero)
        j    end
double: add  a0, a0, a0
        ret
sumto:  beq  a0, zero, base      # sumto(n) 返回 n 加上 sumto(n-1)
        addi sp, sp, -8
        sw   ra, 4(sp)
        sw   a0, 0(sp)
        addi a0, a0, -1
        call sumto
        lw   t0, 0(sp)
        lw   ra, 4(sp)
        addi sp, sp, 8
        add  a0, a0, t0
base:   ret
end:    nop
"""
```

调用与返回是严格的后进先出：最近一次调用的返回地址，就是下一次返回的目标。返回地址栈（return address stack，RAS）直接利用这一点。译码级看到调用（`rd` 是 `x1` 的 `jal` 或 `jalr`）就把 `pc + 4` 压栈，看到返回（`jalr x0, 0(x1)`）就弹出栈顶作为目标。

![返回地址栈。每次调用压入返回地址，每次返回弹出栈顶，作为这条 ret 的目标预测。](fig/ras.svg){width=85%}

```c
// 返回地址栈（RAS）：调用时压入返回地址，返回时弹出。用循环缓冲区实现，满了以后覆盖最旧的项。
#define RAS_N 8
static uint32_t ras[RAS_N];
static unsigned top;                                // 只增不减的栈顶计数，下标是它对 RAS_N 取模
static void ras_push(uint32_t addr) { ras[top++ % RAS_N] = addr; }
static uint32_t ras_pop(void) { return ras[--top % RAS_N]; }
```

```c
  int is_call = c.jump && rd == 1;                // 把返回地址存进 x1 的 jal 和 jalr 是调用
  int is_ret = c.jump && !c.asel && rd == 0 && rs1 == 1;   // jalr x0, 0(x1) 是返回
  if (go && is_ret) pnext = ras_pop();            // 返回的目标取自 RAS，而不是上次的目标
  if (go && is_call) ras_push(f.pc + 4);
```

栈只有 8 项，用循环缓冲区实现：栈顶计数只增不减，下标对 8 取模，调用太深时最老的返回地址被覆盖，这是硬件的真实行为，而不是 bug。`test.py` 用递归深度为 12 的同一程序检验这一点，预测错误从 5 次增加到 43 次。深度只有 5 时，160 次返回的目标都预测正确，预测错误只剩下 gshare 在条件分支上的 5 次。不过，取指级的 BTB 在其中 80 次里取了上一次的目标，要等译码级的 RAS 纠正，仍然损失一个周期。真实的处理器在取指级就识别出返回指令（BTB 的项里记一个类型），直接用 RAS 的栈顶取指，我们的模拟器没有做这一步。

![第 3 步在译码级加入返回地址栈。](fig/front-3.svg){width=100%}

下面是各版本前端在四个程序上的 CPI，方向预测器都是 gshare：

![前端逐步改进之后的 CPI。BTB 对分支密集的循环帮助最大，返回地址栈只对有函数调用的程序有帮助。](fig/cpi.svg){width=85%}

冒泡排序的 CPI 从 1.795 降到 1.333，嵌套循环从 1.500 降到 1.124，函数调用从 1.500 降到 1.160。相关的分支程序的 CPI 只从 1.671 降到 1.504：它的预测错误占了大头，只有提高方向预测的准确率才能改善，这是 BTB 和 RAS 做不到的。

各个预测器的准确率也放在一起看：

![六种预测器在四个测试程序上的准确率。](fig/acc.svg){width=85%}

## 解耦的取指前端

我们的流水线里，取指、预测和译码一环扣一环。真实的处理器每个周期要取多条指令，指令缓存未命中时取指单元还要停下许多个周期，预测器若与取指单元绑在一起，也会跟着停。解耦的取指前端（decoupled front-end）把两者拆开：预测器自己往前跑，把预测出的取指地址一个个放进取指目标队列（fetch target queue，FTQ），取指单元按自己的节奏从队列里取。取指单元因缓存缺失而等待时，预测器仍可继续往前预测，队列里积累的地址可以让取指单元提前预取指令缓存，把缺失的延迟藏起来。预测错误时，后端把两个队列都清空，预测器从正确的地址重新开始。

![解耦的取指前端。预测器与取指单元通过队列相连，各自按自己的节奏工作。](fig/decoupled.svg){width=95%}

CVA6 等开源核的前端也是这样组织的：分支历史表（BHT）里存饱和计数器，配以 BTB 和返回地址栈，预测结果送进取指的队列。我们的模拟器没有指令缓存，取指总能一个周期完成，队列没有用武之地，所以这里只给出结构，不写代码。

## 谓词执行

分支预测解决的是预测得准不准的问题，另一条路是干脆不要分支。谓词执行（predicated execution）把控制依赖变成数据依赖：两边的结果都算出来，再由条件选择留下哪一个。分支不见了，也就没有什么可以预测错的。

![谓词执行。左边是带分支的写法，右边是没有分支的写法：两边都取，由条件选择。](fig/predication.svg){width=85%}

下面的 C 程序把同一个求和任务写成了两种形式。前一种用分支，后一种把条件算成全 1 或全 0 的掩码，用按位与把不该加的数变成 0：

```c
// 带分支的写法：数据没有规律时，这条分支有一半的概率预测错。
int sum_branch(const int *a, int n, int t) {
  int s = 0;
  for (int i = 0; i < n; i++)
    if (a[i] > t) s += a[i];
  return s;
}

// 谓词的写法：先算出条件，再用它生成全 0 或全 1 的掩码，把不该加的数变成 0。没有分支。
int sum_select(const int *a, int n, int t) {
  int s = 0;
  for (int i = 0; i < n; i++) {
    int mask = -(a[i] > t);                    // 条件成立时为 -1（全 1），否则为 0
    s += a[i] & mask;
  }
  return s;
}
```

`test.py` 编译并运行这个程序，检查两种写法的结果相同。哪种写法更快，取决于预测错误的代价与多做的工作之间的平衡。设每次预测错误损失 p 个周期，预测错误的比例是 m，谓词的写法多执行 k 条指令，那么当 m·p 大于 k 时，谓词的写法更快。我们的五级流水线 p 只有 2，k 至少是 2，所以谓词写法即使 m 达到 100% 也划不来；而 p 为 15 的深流水线上，m 超过 13% 就应当改用谓词。这也是编译器和硬件在条件传送（RISC-V 的 Zicond 扩展提供 `czero.eqz` 和 `czero.nez`）上的取舍。

```python
def break_even(extra, penalty):
    """谓词的写法每次多执行 extra 条指令，预测错误一次损失 penalty 个周期。
    预测错误的比例超过这个值时，谓词的写法更快（比例大于 1 说明永远不划算）。"""
    return extra / penalty
```

## 小结

本小节从“总是顺序取指”出发，把前端逐步变成了一个有预测器、BTB 和返回地址栈的部件。预测器各有适合的场合：2 位计数器稳健，gshare 能利用分支之间的相关性，锦标赛预测器让二者按分支各取所长，TAGE 让每条分支自己决定历史的长度；BTB 与返回地址栈解决的是方向预测对了，目标地址却来得太晚的问题。它们的目的是一致的：在结果未知时大概率猜对下一条指令在哪里，使流水线不空转。下一小节开始，处理器一个周期要处理不止一条指令，前端猜错的代价会成倍放大，准确的分支预测因此是超标量和乱序执行的前提。

## 参考来源

- ETH Zürich《Computer Architecture》：2018 秋 Lecture 9 "Branch Prediction"（Onur Mutlu），2017 秋 Lecture 10 "Branch Prediction"
- David A. Patterson, John L. Hennessy,《Computer Organization and Design, RISC-V Edition》第 4 章 4.8 节 "Control Hazards"
- John L. Hennessy, David A. Patterson,《Computer Architecture: A Quantitative Approach》第 3 章中关于分支预测的一节，以及附录 C 中的控制冒险
- James E. Smith, "A Study of Branch Prediction Strategies", ISCA 1981（饱和计数器）
- Tse-Yu Yeh, Yale N. Patt, "Two-Level Adaptive Training Branch Prediction", MICRO 1991；Shien-Tai Pan, Kimming So, Joseph T. Rahmeh, "Improving the Accuracy of Dynamic Branch Prediction Using Branch Correlation", ASPLOS 1992（分支之间的相关性）
- Scott McFarling, "Combining Branch Predictors", DEC WRL Technical Note TN-36, 1993（gshare 与锦标赛预测器）
- Richard E. Kessler, "The Alpha 21264 Microprocessor", IEEE Micro, 1999
- André Seznec, Pierre Michaud, "A Case for (Partially) TAgged GEometric History Length Branch Prediction", Journal of Instruction-Level Parallelism, 2006
- Johnny K. F. Lee, Alan Jay Smith, "Branch Prediction Strategies and Branch Target Buffer Design", IEEE Computer, 1984（BTB）
- David R. Kaeli, Philip G. Emma, "Branch History Table Prediction of Moving Target Branches Due to Subroutine Returns", ISCA 1991（返回地址栈）
- Glenn Reinman, Brad Calder, Todd Austin, "Fetch Directed Instruction Prefetching", MICRO 1999（解耦的取指前端）
- J. R. Allen 等，"Conversion of Control Dependence to Data Dependence", POPL 1983（谓词执行）；RISC-V International，Zicond 扩展规范
- OpenHW Group CVA6 设计文档中的 "Branch Prediction" 一节

本小节的图均为本书自绘，源文件在 `fig/` 目录；代码在 `code/` 目录。
