# 多线程与多核

## 等待访存时流水线空转

<!-- 大纲 硬件多线程 -->

::: 上下
![](fig/timeline-idle.svg){width=85%}

```c
  // MEM：lw 在这里发现缺失。数据存储器的内容立刻读出，但寄存器要等 lat 个周期之后才能写；
  // 它后面已经进入流水线的指令统统作废，PC 退回 lw 的下一条，等数据回来再重新取指。
  uint32_t rdata = DMEM(e.res);
  if (e.c.memrw) DMEM(e.res) = e.sdata;
  int miss = e.live && e.c.wbsel == WB_MEM;
  if (miss) { pend = (Pend){ 1, e.rd, rdata, cycle + lat }; pc[0] = e.pc + 4; }
  memwb = (MEMWB){ e.live, e.c.wbsel == WB_MEM ? rdata : e.res, e.c, e.rd };
  if (miss) memwb.c.regwen = 0;
```
:::

每次 lw 都要等 lat 个周期，缺失的 lw 后面的指令作废，线程停止取指。延迟为 20 个周期时，流水线五分之四的时间是空的。

## 细粒度多线程

::: 上下
![](fig/arch-1.svg){width=64%}

```c
  int t = cycle % NT;
  ifid = (IFID){0};
  if (t < nthreads && !pend[t].live && !(taken && d.tid == (uint32_t)t)) {
    uint32_t w = imem[pc[t] / 4];
    ifid = (IFID){ w != 0 && w != HALT, t, pc[t], w };
    pc[t] += 4;
  }
  if (taken) pc[d.tid] = alu;
```
:::

两套 PC 和寄存器堆，每个周期轮流从一个线程取指。同一个线程的相邻指令相隔两个周期，所以只需要从 MEM/WB 前递，也不需要检测 load-use 冒险。

## 粗粒度多线程

::: 上下
![](fig/lanes-coarse.svg){width=62%}

```c
  // IF：只要当前线程还能取指就一直取它的指令。当前线程因为缺失而停下，或者执行完了，
  // 才切换到下一个能取指的线程。切换时当前线程在流水线里的年轻指令已经作废，需要重新填充。
  if (pend[cur].live || finished[cur])
    for (int k = 1; k < NT; k++) {
      int t = (cur + k) % NT;
      if (t < nthreads && !pend[t].live && !finished[t]) { cur = t; break; }
    }
```
:::

当前线程全速运行，遇到缺失才切换到另一个线程，切换要冲刷流水线，前递还要比较线程编号。延迟较长时它比细粒度多线程更快。

## 同时多线程

![](fig/smt.svg){width=70%}

超标量核每个周期有多个发射槽，同时多线程让同一个周期里的发射槽来自不同的线程，把单个线程填不满的槽用上。

## 两个核共享内存

<!-- 大纲 多核与共享内存 -->

::: 上下
![](fig/multicore-shared.svg){width=40%}

```c
// 每个核有自己的一套流水线寄存器，PC 和寄存器堆是 pc[核号] 与 x[核号]。
typedef struct { IFID ifid; IDEX idex; EXMEM exmem; MEMWB memwb; Pend pend; } Core;
static Core core[NT];
```

```c
void step(void) {
  core_step(0);
  if (nthreads > 1 && cycle >= delay_b) core_step(1);
  cycle++;
}
```
:::

每个核都是一台完整的单线程流水线机器，两个核依次前进，只通过共享的数据存储器相互影响。

## 数据竞争

::: 上下
![](fig/multicore-race.svg){width=58%}

```python
expect_race = {0: 10, 3: 10, 12: 11, 50: 13, 100: 15, 200: 20}
for delay, v in expect_race.items():
    got = sorted(mt("c0", P, P, delay=delay)[0])
    again = sorted(mt("c0", P, P, delay=delay)[0])
    final = next(int(w.split("=")[1]) for w in got if w.startswith("M[512]"))
    print(f"  delay={delay:3} 计数器={final}")
    report(final == v and got == again and final <= 2 * N, "c0 数据竞争", f"delay={delay}")
```
:::

两个核各对同一个计数器加 10 次，结果通常小于 20，取决于两个核的相对节奏。固定的交错方式让这个错误每次都能复现。

## 原子指令

::: 上下
![](fig/multicore-amo.svg){width=50%}

```python
# amoadd.w rd, rs2, (rs1)：操作码 0x2f，funct3 为 2 表示按字，funct5 为 0 表示加法，aq 和 rl 位都取 0
amoadd = lambda rd, rs2, rs1: R(0, rs2, rs1, 2, rd, 0x2f)
```

```c
  uint32_t rdata = DMEM(e.res);
  if (e.c.memrw) DMEM(e.res) = e.sdata;
  if (e.c.amo) DMEM(e.res) = rdata + e.sdata;
```
:::

amoadd.w 把读、加、写合成存储器里不可分割的一次访存，两个核各加 10 次，结果恰好是 20。

## 缓存带来的新问题

![](fig/multicore-cache.svg){width=60%}

私有缓存里的副本可能过期，需要缓存一致性协议来维护，这是“缓存一致性与内存一致性模型”小节的内容。

## 异构多核

<!-- 大纲 异构多核与串行瓶颈 -->

![](fig/multicore-hetero.svg){width=60%}

大核跑延迟敏感的任务，小核跑并行的后台任务，同样的面积和功耗下得到更高的整体效率。

## 加速串行瓶颈

![](fig/multicore-amdahl.svg){width=78%}

阿姆达尔定律说明串行部分限制了多核的加速比；把串行部分放在更快的核上，可以明显提高加速比。
