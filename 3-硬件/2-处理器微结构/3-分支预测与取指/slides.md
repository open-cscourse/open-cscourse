# 分支预测与取指

## 每次预测错误都要冲刷流水线

<!-- 大纲 误预测的代价 -->

::: 上下
![](fig/timeline-miss.svg){width=62%}

```python
def cpi_model(n, stalls, miss, penalty=2):
    """n 条指令的程序：每条指令一个周期，加上流水线填充的 4 个周期、load-use 的停顿，
    以及每次预测错误损失的 penalty 个周期。"""
    return (n + 4 + stalls + penalty * miss) / n
```
:::

控制转移指令占比为 f、其中预测错误的比例为 m、每次损失 p 个周期，CPI 约为 1 + f·m·p。五级流水线里 p 是 2，更深的流水线里 p 要大得多。

## 前端为每条指令预测下一个地址

::: 上下
![](fig/front-0.svg){width=70%}

```c
  int taken = d.c.jump || (d.c.branch && branch_cond(d.f3, ra, rb));
  uint32_t next = taken ? (alu & ~1u) : d.pc + 4;
  int miss = d.live && next != d.pnext;
  if (d.live && !wbflush && (d.c.branch || d.c.jump)) { ncontrol++; nmiss += miss; }
```
:::

每条指令带着前端预测的下一个地址 pnext，执行级算出真正的 next，不同就冲刷。

## 补上 bne、blt、bge 和 jalr

::: 上下
```python
bne  = lambda a, b, off: B(off, b, a, 1, 0x63)
blt  = lambda a, b, off: B(off, b, a, 4, 0x63)
bge  = lambda a, b, off: B(off, b, a, 5, 0x63)
jalr = lambda rd, a, imm: I(imm, a, 0, rd, 0x67)
```

```c
static inline int branch_cond(uint32_t f3, uint32_t a, uint32_t b) {
  int lt = (int32_t)a < (int32_t)b;
  return f3 == 0 ? a == b : f3 == 1 ? a != b : f3 == 4 ? lt : f3 == 5 ? !lt : 0;
}
```
:::

四条条件分支只有 funct3 不同；call 是 jal x1，ret 是 jalr x0, 0(x1)。

## 第一个测试程序是嵌套循环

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

外层循环 30 次，内层每次 4 趟，内层的回跳分支成立 3 次、不成立 1 次，周而复始。

## 预测器只有两个函数

<!-- 大纲 预测器与静态预测 -->

::: 上下
![](fig/front-1.svg){width=58%}

```c
typedef struct {
  const char *name;
  // 询问分支指令（地址为 pc，跳转目标为 target）是否会跳转：返回 1 表示预测跳转。
  int (*predict)(uint32_t pc, uint32_t target);
  // 分支的真实结果 taken 确定之后，用它训练预测器。
  void (*update)(uint32_t pc, int taken);
} Predictor;
```
:::

流水线在译码级调用 predict，在执行级确认后调用 update，内部对流水线不可见。

## 在译码级预测

![](fig/timeline-cases.svg){width=56%}

预测对了并且跳转，译码级给出目标，损失一个周期；预测错了，执行级发现，损失两个周期。

## 译码级预测，执行级训练

::: 上下
```c
  uint32_t guess = f.pc + 4, pnext = guess;
  int go = f.live && !cause && !stall && !miss && !wbflush;
  if (go && c.branch) pnext = bp->predict(f.pc, f.pc + imm) ? f.pc + imm : guess;
  if (go && c.jump && c.asel) pnext = f.pc + imm;
  int redirect = pnext != guess;
```

```c
  if (miss) { ifid = (IFID){0}; pc = next; }
  else if (redirect) { ifid = (IFID){0}; pc = pnext; }
  else if (!stall) { ifid = (IFID){ 1, pc, imem[pc / 4] }; pc = pc + 4; }
```

```c
  if (d.live && !wbflush && d.c.branch)
    bp->update(d.pc, taken);
```

```c
  while (scanf("%u %u %u", &pc, &target, &taken) == 3) {
    n++;
    miss += bp->predict(pc, target) != (int)taken;
    bp->update(pc, (int)taken);
  }
```
:::

预测器经历的序列与按程序顺序逐条处理分支记录完全一样，bpsim 据此回放。

## 静态预测

::: 上下
```c
// 静态预测：不看历史，只看分支本身。
static int never_predict(UNUSED uint32_t pc, UNUSED uint32_t target) { return 0; }
static int btfn_predict(uint32_t pc, uint32_t target) { return target < pc; }
static void no_update(UNUSED uint32_t pc, UNUSED int taken) {}
```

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
:::

静态预测不看历史。冒泡排序里的 bge 取决于数据，静态预测只能猜对一部分。

## 1 位预测器

<!-- 大纲 动态预测器 -->

::: 上下
![](fig/table1bit.svg){width=52%}

```c
// 1 位预测器：每个下标一位，记住这条分支上一次是否跳转。
static uint8_t last[N];
static int one_predict(uint32_t pc, UNUSED uint32_t target) { return last[IDX(pc)]; }
static void one_update(uint32_t pc, int taken) { last[IDX(pc)] = taken; }
```
:::

每项一位，记住上一次的结果。嵌套循环的内层每次循环错两次，准确率只有 58.7%。

## 2 位饱和计数器

::: 上下
![](fig/fsm2bit.svg){width=52%}

```c
// 2 位饱和计数器：0、1 预测不跳转，2、3 预测跳转；跳转加一，不跳转减一，到 0 和 3 为止。
static uint8_t ctr[N];
static int two_predict(uint32_t pc, UNUSED uint32_t target) { return ctr[IDX(pc)] >= 2; }
static void bump(uint8_t *c, int taken) {
  if (taken) { if (*c < 3) (*c)++; }
  else if (*c > 0) (*c)--;
}
static void two_update(uint32_t pc, int taken) { bump(&ctr[IDX(pc)], taken); }
```
:::

计数器要连续两次反常才改变预测，内层循环每次只在退出时错一次，准确率提高到 76.7%。

## 分支之间的相关性

<!-- 大纲 相关性与全局历史 -->

::: {.并排 left=45%}
![](fig/corr.svg){width=100%}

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
:::

分支二的结果由分支一决定，但单看分支二自己的历史毫无规律，2 位计数器只猜对 49%。

## 全局历史与 gshare

::: 上下
![](fig/gshare.svg){width=52%}

```c
// gshare：把最近 HBITS 次分支的结果（全局历史）与 pc 异或，得到计数器的下标。
#define HBITS 5
static uint8_t gctr[N];
static uint32_t ghist;
static uint32_t gidx(uint32_t pc) { return (IDX(pc) ^ ghist) % N; }
static int gshare_predict(uint32_t pc, UNUSED uint32_t target) { return gctr[gidx(pc)] >= 2; }
static void gshare_update(uint32_t pc, int taken) {
  bump(&gctr[gidx(pc)], taken);
  ghist = ((ghist << 1) | (uint32_t)taken) & ((1u << HBITS) - 1);
}
```
:::

最近几次分支的结果与 pc 异或作为下标，分支二的准确率从 49% 提高到 98%。

## 锦标赛预测器

<!-- 大纲 现代预测器 -->

::: 上下
![](fig/tournament.svg){width=42%}

```c
// 锦标赛预测器：2 位计数器与 gshare 各自预测，再由选择器表按 pc 决定听谁的。
static uint8_t choose[N];
static int tour_predict(uint32_t pc, uint32_t target) {
  return choose[IDX(pc)] >= 2 ? gshare_predict(pc, target) : two_predict(pc, target);
}
static void tour_update(uint32_t pc, int taken) {
  int a = two_predict(pc, 0), b = gshare_predict(pc, 0);
  if (a != b) bump(&choose[IDX(pc)], b == taken);
  two_update(pc, taken);
  gshare_update(pc, taken);
}
```
:::

选择器按 pc 索引，两个预测器的结果不同时，它向预测对的一方靠拢。

## 六种预测器在四个程序上的准确率

![](fig/acc.svg){width=54%}

没有哪种预测器在所有程序上都最好；锦标赛预测器不比 2 位计数器差，也不比 gshare 差多少。

## TAGE 的思想

![](fig/tage.svg){width=62%}

多张表使用几何级数增长的历史长度，标记吻合的表里历史最长的那张给出预测。

## 分支目标缓冲

<!-- 大纲 目标预测 -->

::: 上下
![](fig/btb.svg){width=50%}

```c
// 分支目标缓冲（BTB）：直接映射，以指令地址的低位做下标，用完整的指令地址做标记。
// 里面只记录跳转过的控制转移指令和它们上一次跳转的目标。
#define BTB_N 16
typedef struct { int valid; uint32_t tag, target; } BTBEntry;
static BTBEntry btb[BTB_N];
```

```c
  if (d.live && !wbflush && taken)
    btb[d.pc / 4 % BTB_N] = (BTBEntry){ 1, d.pc, next };
```
:::

BTB 记住跳转过的指令和目标，取指级用 pc 查表，命中就直接从目标取指。

## 取指级查 BTB

::: 上下
![](fig/front-2.svg){width=54%}

```c
  if (miss) { ifid = (IFID){0}; pc = next; }
  else if (redirect) { ifid = (IFID){0}; pc = pnext; }
  else if (!stall) {
    BTBEntry h = btb[pc / 4 % BTB_N];
    int hit = h.valid && h.tag == pc;
    ifid = (IFID){ 1, pc, imem[pc / 4], hit, h.target };
    pc = hit ? h.target : pc + 4;
  }
```
:::

取指级命中时把目标记在 IF/ID 里并直接取指，没有命中就顺序取指。

## 译码级纠正取指级的方向

::: 上下
![](fig/timeline-btb.svg){width=44%}

```c
  uint32_t guess = f.steer ? f.stgt : f.pc + 4, pnext = guess;
  int go = f.live && !cause && !stall && !miss && !wbflush;
  if (go && c.branch) pnext = bp->predict(f.pc, f.pc + imm) ? f.pc + imm : f.pc + 4;
  if (go && c.jump && c.asel) pnext = f.pc + imm;
  int redirect = pnext != guess;
```
:::

命中并且预测正确的跳转没有损失；这次是否跳转仍由方向预测器决定。

## 返回地址栈

::: 上下
![](fig/ras.svg){width=52%}

```c
// 返回地址栈（RAS）：调用时压入返回地址，返回时弹出。用循环缓冲区实现，满了以后覆盖最旧的项。
#define RAS_N 8
static uint32_t ras[RAS_N];
static unsigned top;
static void ras_push(uint32_t addr) { ras[top++ % RAS_N] = addr; }
static uint32_t ras_pop(void) { return ras[--top % RAS_N]; }
```

```c
  int is_call = c.jump && rd == 1;
  int is_ret = c.jump && !c.asel && rd == 0 && rs1 == 1;
  if (go && is_ret) pnext = ras_pop();
  if (go && is_call) ras_push(f.pc + 4);
```
:::

调用时压入返回地址，返回时弹出栈顶作为目标预测；BTB 记住的上一次目标对 ret 没有用。

## 前端各部件的作用

![](fig/cpi.svg){width=56%}

BTB 对分支密集的循环帮助最大，返回地址栈只对有函数调用的程序有帮助。

## 解耦的取指前端

<!-- 大纲 取指前端与谓词执行 -->

![](fig/decoupled.svg){width=92%}

预测器把取指地址放进队列，取指单元按自己的节奏取指；预测错误时后端清空队列。

## 谓词执行

::: {.并排 left=42%}
![](fig/predication.svg){width=100%}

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
    int mask = -(a[i] > t);
    s += a[i] & mask;
  }
  return s;
}
```
:::

两边都算，再由条件选择，没有分支就没有预测错误；p 越大、错误率越高，越值得这样做。
