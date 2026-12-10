# 缓存一致性与内存一致性模型

## 两个核各有缓存，读到了过时的值

<!-- 大纲 缓存一致性问题 -->

::: {.并排 left=52%}
![](fig/incoherent.svg){width=100%}

```c
uint32_t core_load(int c, uint32_t addr) {
  Line *l = find(c, addr);
  if (l) hits++; else { misses++; l = fill(c, addr); }
  l->used = ++now;
  return l->data[(addr >> 2) % BLOCK_WORDS];
}

void core_store(int c, uint32_t addr, uint32_t value) {
  Line *l = find(c, addr);
  if (l) hits++; else { misses++; l = fill(c, addr); }
  l->used = ++now;
  l->data[(addr >> 2) % BLOCK_WORDS] = value;
  l->dirty = 1;
}
```
:::

每个核有私有的写回缓存，写只修改自己的副本，不通知别人。核 1 写入 7 之后，核 0 再读同一个地址，命中自己的缓存，读到的还是 0。

## 一致性要求同一个块的访问权限有序转移

![](fig/swmr.svg){width=88%}

对同一个缓存块，时间被分成只读时期和读写时期，读写时期里只有一个核持有它。这就是单写多读的不变式，所有对同一地址的写因此有统一的次序。

## 监听总线上的 MSI 协议

<!-- 大纲 监听协议 MSI 与 MESI -->

::: {.并排 left=50%}
![](fig/msi.svg){width=100%}

```c
static void bus(int c, Bus type, uint32_t addr) {
  if (type == BUS_RD) bus_rd++; else if (type == BUS_RDX) bus_rdx++; else bus_upgr++;
  for (int o = 0; o < CORES; o++) {
    if (o == c) continue;
    snoops++;
    Line *l = find(o, addr);
    if (!l) continue;
    if (l->state == M) {
      memcpy(home(addr >> BLOCK_BITS), l->data, sizeof l->data);
      flushes++;
    }
    l->state = type == BUS_RD ? S : I;
  }
}
```
:::

每个缓存行处于无效、共享和已修改三种状态之一。核在总线上发出事务，其他缓存监听并按协议降级、作废或写回。

## MSI 的状态转移

| 当前状态 | 本核读 | 本核写 | 监听到 BusRd | 监听到 BusRdX | 监听到 BusUpgr |
|---|---|---|---|---|---|
| I | 发出 BusRd，转到 S | 发出 BusRdX，转到 M | 保持 I | 保持 I | 保持 I |
| S | 命中，保持 S | 发出 BusUpgr，转到 M | 保持 S | 转到 I | 转到 I |
| M | 命中，保持 M | 命中，保持 M | Flush，转到 S | Flush，转到 I | 不会发生 |

表里列出每种状态遇到本核的读写，以及监听到另外三种总线事务时的处理。Flush 表示持有已修改副本的缓存把数据写回主存。

## MSI 读写的实现和一次共享访问的过程

::: {.并排 left=50%}
| 步骤 | 操作 | 总线事务 | 核 0 | 核 1 |
|---|---|---|---|---|
| 1 | 核 0 读 | BusRd | S | I |
| 2 | 核 1 读 | BusRd | S | S |
| 3 | 核 0 写 | BusUpgr | M | I |
| 4 | 核 1 读 | BusRd，核 0 Flush | S | S |
| 5 | 核 1 写 | BusUpgr | I | M |
| 6 | 核 0 读 | BusRd，核 1 Flush | S | S |

```c
uint32_t core_load(int c, uint32_t addr) {
  Line *l = find(c, addr);
  if (l) hits++;
  else { misses++; bus(c, BUS_RD, addr); l = fill(c, addr); l->state = S; }
  l->used = ++now;
  check(addr);
  return l->data[(addr >> 2) % BLOCK_WORDS];
}

void core_store(int c, uint32_t addr, uint32_t value) {
  Line *l = find(c, addr);
  if (l) {
    hits++;
    if (l->state == S) bus(c, BUS_UPGR, addr);
  } else { misses++; bus(c, BUS_RDX, addr); l = fill(c, addr); }
  l->state = M;
  l->used = ++now;
  l->data[(addr >> 2) % BLOCK_WORDS] = value;
  check(addr);
}
```
:::

写命中共享行时只需发出 BusUpgr，写缺失发出 BusRdX。每次读写之后，`check` 会检查单写多读的不变式。

## MESI 用独占状态省去一次总线事务

::: {.并排 left=50%}
![](fig/mesi.svg){width=100%}

```c
void core_store(int c, uint32_t addr, uint32_t value) {
  Line *l = find(c, addr);
  if (l) {
    hits++;
    if (l->state == S) bus(c, BUS_UPGR, addr);
    else if (l->state == E) silent++;
  } else { misses++; bus(c, BUS_RDX, addr); l = fill(c, addr); }
  l->state = M;
  l->used = ++now;
  l->data[(addr >> 2) % BLOCK_WORDS] = value;
  check(addr);
}
```
:::

读缺失时如果总线上的共享信号为低，块放成独占，之后写它不必再发出任何事务。先读后写 64 个私有块，MSI 要 128 次事务，MESI 只要 64 次。

## 同一个块里的两个计数器互相拖慢

<!-- 大纲 伪共享 -->

::: {.并排 left=50%}
![](fig/fsdata.svg){width=100%}

```c
static void *worker(void *arg) {
  Job *j = arg;
  cpu_set_t set;
  CPU_ZERO(&set);
  CPU_SET(j->cpu, &set);
  pthread_setaffinity_np(pthread_self(), sizeof set, &set);
  for (long i = 0; i < ITER; i++) atomic_fetch_add_explicit(j->counter, 1, memory_order_relaxed);
  return NULL;
}
```
:::

一致性的单位是缓存块。两个线程各写自己的计数器，只要它们在同一个块里，块就在两个核之间来回传递，每次递增从 7 纳秒变成 30 纳秒以上。

## 目录协议用位向量记录共享者

<!-- 大纲 目录协议 -->

::: {.并排 left=50%}
![](fig/directory.svg){width=100%}

```c
typedef struct { uint32_t sharers; int dirty; } DirEntry;
static DirEntry dir[BLOCKS];
```

```c
static void dir_read(int c, uint32_t addr) {
  DirEntry *d = &dir[addr >> BLOCK_BITS];
  send(READ_REQ);
  if (d->dirty) {
    int o = __builtin_ctz(d->sharers);
    Line *l = find(o, addr);
    send(FETCH);
    memcpy(home(addr >> BLOCK_BITS), l->data, sizeof l->data);
    send(WB_DATA);
    l->state = S;
    d->dirty = 0;
  }
  send(DATA);
  d->sharers |= 1u << c;
}
```
:::

目录为每个块记录一个脏位和一个位向量。读请求时脏位为 0，目录直接回复数据，一共 2 条消息，脏位为 1 时要先取回数据，一共 4 条消息。

## 目录协议处理写请求

::: {.并排 left=46%}
![](fig/dirwrite.svg){width=100%}

```c
// 目录收到核 c 对 addr 所在块的写请求。have_copy 为真表示 c 已有只读副本，只需要升级权限。
static void dir_write(int c, uint32_t addr, int have_copy) {
  DirEntry *d = &dir[addr >> BLOCK_BITS];
  send(have_copy ? UPGRADE_REQ : WRITE_REQ);
  if (d->dirty) {
    int o = __builtin_ctz(d->sharers);
    Line *l = find(o, addr);
    send(FETCH_INV);
    memcpy(home(addr >> BLOCK_BITS), l->data, sizeof l->data);
    send(WB_DATA);
    l->state = I;
  } else {
    for (int o = 0; o < CORES; o++)
      if (o != c && (d->sharers >> o & 1)) { send(INV); find(o, addr)->state = I; send(INV_ACK); }
  }
  send(have_copy ? GRANT : DATA);
  d->sharers = 1u << c;
  d->dirty = 1;
}
```
:::

写请求要让每个共享者作废并确认，另有 k 个共享者时是 2 加 2k 条消息。8 个核各写自己的数据时，目录协议不打扰任何别的核，监听协议每次事务要打扰 7 个。

## 设备的 DMA 绕过处理器的缓存

<!-- 大纲 设备与 DMA -->

![](fig/dma.svg){width=92%}

设备直接读写主存，会读到还留在缓存里的旧数据，也会让缓存里的副本过时。解法是软件显式维护缓存，或者让设备接入一致性互连。

## 顺序一致性

<!-- 大纲 内存一致性模型 -->

![](fig/sc.svg){width=66%}

SB 测试的四条指令一共有 6 种交错，结果只有三种，r1 和 r2 不会同时为 0。顺序一致性要求所有核看到同一个串行的次序。

## 存储缓冲使写晚于读对其他核可见

::: {.并排 left=36%}
![](fig/sb.svg){width=100%}

```c
// 读指令先在本核的存储缓冲里从新到旧查找同一地址，找到就直接取用，否则读缓存。
static uint32_t load(int c, uint32_t addr) {
  for (int i = sb[c].n - 1; i >= 0; i--)
    if (sb[c].e[i].addr == addr) return sb[c].e[i].value;
  return core_load(c, addr);
}

// 把缓冲里最老的写操作真正写进缓存，这时它才对其他核可见。
static void drain(int c) {
  core_store(c, sb[c].e[0].addr, sb[c].e[0].value);
  for (int i = 1; i < sb[c].n; i++) sb[c].e[i - 1] = sb[c].e[i];
  sb[c].n--;
}

// 执行核 c 的下一条指令。有存储缓冲时，写指令只是进入缓冲，核马上就可以继续往下执行。
static void exec(int c) {
  const Op *op = &prog[c][pc[c]++];
  if (op->kind == LOAD) reg[c] = load(c, op->addr);
  else if (use_buffer) sb[c].e[sb[c].n++] = (Entry){ op->addr, op->value };
  else core_store(c, op->addr, op->value);
}
```
:::

写先进入存储缓冲，核马上继续执行，读越过缓冲直接读缓存。两个核的读都先于对方的写进入缓存，r1 和 r2 就都是 0。

## 穷举所有调度复现 SB 的结果

::: {.并排 left=44%}
![](fig/sbtime.svg){width=100%}

```c
// 事件 2c 是核 c 执行下一条指令，事件 2c+1 是核 c 的存储缓冲排空一项。
static int enabled(int ev) {
  int c = ev / 2;
  return ev % 2 ? sb[c].n > 0 : pc[c] < LEN && sb[c].n < BUF;
}

static void run(const int *path, int len) {
  memset(cache, 0, sizeof cache); memset(mem, 0, sizeof mem);
  memset(sb, 0, sizeof sb); memset(pc, 0, sizeof pc); memset(reg, 0, sizeof reg);
  for (int i = 0; i < len; i++) { if (path[i] % 2) drain(path[i] / 2); else exec(path[i] / 2); }
}

static int outcome[2][2];

// 深度优先枚举所有调度，每走一步都重放一遍已有的路径，再看下一步有哪些事件可以发生。
static void explore(int *path, int depth) {
  int next[2 * CORES], n = 0;
  run(path, depth);
  for (int ev = 0; ev < 2 * CORES; ev++) if (enabled(ev)) next[n++] = ev;
  if (n == 0) { outcome[reg[0]][reg[1]]++; return; }
  for (int i = 0; i < n; i++) { path[depth] = next[i]; explore(path, depth + 1); }
}
```
:::

没有存储缓冲时 6 种调度里没有 (0, 0)，加入缓冲后 80 种调度里有 18 种得到 r1 和 r2 都是 0。

## 在真实机器上运行 SB 测试

::: {.并排 left=55%}
![](fig/sbdata.svg){width=100%}

```c
static int relaxed(_Atomic int *mine, _Atomic int *theirs) {
  atomic_store_explicit(mine, 1, memory_order_relaxed);
  return atomic_load_explicit(theirs, memory_order_relaxed);
}
static int fenced(_Atomic int *mine, _Atomic int *theirs) {
  atomic_store_explicit(mine, 1, memory_order_relaxed);
  atomic_thread_fence(memory_order_seq_cst);
  return atomic_load_explicit(theirs, memory_order_relaxed);
}
static int seq_cst(_Atomic int *mine, _Atomic int *theirs) {
  atomic_store(mine, 1);
  return atomic_load(theirs);
}
```
:::

在一台 Xeon 虚拟机上，两个线程各跑 200 万轮，宽松的原子操作出现了 21550 次 r1 和 r2 都是 0，加屏障和顺序一致的版本一次也没有。

## 内存屏障让读等到前面的写对外可见

::: {.并排 left=56%}
![](fig/fence.svg){width=100%}

```c
typedef struct { int kind; uint32_t addr; uint32_t value; } Op;
enum { X = 0x100, Y = 0x200, LEN = 3 };
static const Op prog[CORES][LEN] = {
  { { STORE, X, 1 }, { FENCE, 0, 0 }, { LOAD, Y, 0 } },
  { { STORE, Y, 1 }, { FENCE, 0, 0 }, { LOAD, X, 0 } },
};
```

```c
// 屏障要等本核的存储缓冲排空之后才能执行，它后面的指令也就都在这些写对其他核可见之后才执行。
static int enabled(int ev) {
  int c = ev / 2;
  if (ev % 2) return sb[c].n > 0;
  if (pc[c] >= LEN) return 0;
  return prog[c][pc[c]].kind == FENCE ? sb[c].n == 0 : sb[c].n < BUF;
```
:::

屏障要等本核的存储缓冲排空才能完成，后面的读就不会再抢在前面的写之前。屏障不向其他线程推送数据，它只让这个核等待。

## 各种体系结构的内存模型

<!-- 大纲 各体系结构的对照 -->

![](fig/models.svg){width=100%}

x86-TSO 只允许先写后读被打乱，ARMv8 和 RISC-V 的 RVWMO 允许四类全部被打乱，依赖和屏障才能强加次序。
