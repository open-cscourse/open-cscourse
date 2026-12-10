# 缓存一致性与内存一致性模型

3.3.1 的缓存模拟器只有一个处理器。现在的芯片上有几个到几十个核，每个核都有自己的一级和二级缓存，只共享下面的总线或者互连网络和主存。这样一来，同一个内存地址的数据可以同时存在于好几个缓存里，其中一个核写了它，别的核手里的副本就过时了。本小节要回答两个相关但不同的问题。第一个问题是怎样让各个缓存里的副本不互相矛盾，这是缓存一致性（cache coherence）。第二个问题是，即使副本不矛盾，不同地址上的读写在其他核看来是什么次序，这是内存一致性模型（memory consistency model）。

我们把 3.3.1 的缓存模拟器扩展为多核。每个核有一个私有的写回缓存，块大小、组数、路数和 LRU 替换都和 3.3.1 的第 4 步一样，共享一个总线和一块主存。和 3.3.1 不同的是，一致性问题表现为某个核读到了错误的值，所以这里的缓存行要保存真正的数据，模拟器的接口也变成读和写一个字，读返回读到的值。从一个没有任何协议的版本出发，先看错误是怎样产生的，再依次加入监听总线上的 MSI 协议、MESI 协议和目录协议，用总线事务数和消息数衡量它们的开销。然后用真实机器上的两个线程测量伪共享，讨论设备与 DMA 的一致性。后半部分转向内存一致性模型。先给出顺序一致性，再在模拟器里加入存储缓冲复现 SB 石蕊测试的反直觉结果，在真实机器上运行同一个测试并计数，加入屏障使这个结果消失，最后对照 x86、ARM 和 RISC-V 的模型。

本小节需要的原子指令和线程的背景见 3.2.5，设备和 DMA 本身的机制见 3.5.2，语言层面的内存模型见 5.1.4。

## 两个核各有缓存，读到了过时的值

先看没有任何一致性协议的多核缓存。每个核有一个缓存，每一行除了有效位、脏位和标记，还保存一个 64 字节块的内容，也就是 16 个 32 位的字。主存是一个字数组，一个块在主存里的位置由块号乘以每块的字数得到。读写的地址是字节地址，要访问的字是块内偏移除以 4。

![两个核各有私有的写回缓存，共享总线和主存。核 1 向 x 写入 7 之后，核 0 的缓存里仍然是旧值 0。蓝色是核 1 的写入。](fig/incoherent.svg){width=66%}

```c
typedef struct { int valid, dirty; uint32_t tag; uint64_t used; uint32_t data[BLOCK_WORDS]; } Line;
static Line cache[CORES][SETS][WAYS];      // 每个核一个私有缓存，结构与 3.3.1 的写回缓存相同，但每行多存了数据
static uint32_t mem[MEM_WORDS];            // 所有核共享的主存
static uint64_t now;
static long hits, misses, writebacks;

static uint32_t *home(uint32_t block) { return &mem[block * BLOCK_WORDS]; }   // 块在主存里的位置
```

`find` 在核 c 的缓存里按组和标记查找，`fill` 为缺失的块腾出一行，它在组里找一个无效行，没有的话选最久没有用过的行，如果它是脏的就先写回主存，然后从主存装入新的块。这些和 3.3.1 的写回缓存完全一致，只是多了数据的复制。

```c
static Line *find(int c, uint32_t addr) {
  uint32_t block = addr >> BLOCK_BITS;
  Line *set = cache[c][block % SETS];
  for (int w = 0; w < WAYS; w++)
    if (set[w].valid && set[w].tag == block / SETS) return &set[w];
  return NULL;
}

// 在核 c 的缓存里为 addr 所在的块腾出一行，脏的受害者先写回主存，再从主存装入这个块。
static Line *fill(int c, uint32_t addr) {
  uint32_t block = addr >> BLOCK_BITS, index = block % SETS;
  Line *set = cache[c][index], *v = &set[0];
  for (int w = 0; w < WAYS; w++) {
    if (!set[w].valid) { v = &set[w]; break; }
    if (set[w].used < v->used) v = &set[w];
  }
  if (v->valid && v->dirty) {
    memcpy(home(v->tag * SETS + index), v->data, sizeof v->data);
    writebacks++;
  }
  v->valid = 1; v->dirty = 0; v->tag = block / SETS;
  memcpy(v->data, home(block), sizeof v->data);
  return v;
}
```

读和写都是先查自己的缓存，命中就直接用，缺失就取块。写只修改自己缓存里的副本，并把脏位置 1，不通知任何其他核。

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
  l->dirty = 1;                            // 写回缓存只改自己的副本，不通知任何人
}
```

测试驱动 `main.c` 从标准输入读取各个核的访存序列，每行形如 `0 R 0x40` 或 `1 W 0x40 7`，同时自己维护一份标准答案，也就是按访问次序每个地址上最后写入的值。如果一次读返回的值与标准答案不同，就记为读到了过时的值。让核 0 先读地址 0x40，核 1 再向它写入 7，然后核 0 再读一次，驱动打印的结果如下。

```
核 0 读 0x40 得到 0
核 0 读 0x40 得到 0，但最新写入的值是 7
核 1 读 0x40 得到 7
```

核 0 第一次读把值为 0 的块放进了自己的缓存。核 1 写 7 时只改了自己缓存里的副本，核 0 的副本没有任何变化，所以核 0 第二次读命中自己的缓存，得到的还是 0，尽管写入已经发生在它之前。主存里的值也还是 0，只有核 1 的缓存被替换出去时才会更新。如果两个核先后写同一个地址，情况更糟，两个缓存各留着自己写的值，哪一个先被写回、哪一个最后留在主存里，取决于替换的次序，没有人能说出这个地址的“最终值”是什么。写回缓存让副本在没有协议的情况下各自演化，这就是缓存一致性问题。

## 一致性的含义

要修正这个问题，先要说清楚什么样的行为是对的。对一个内存地址，缓存一致性要求以下三条。第一，一个核写了某个地址，之后没有别的核写它，那么这个核再读它，读到的就是自己写的值。第二，一个核写了某个地址之后，别的核经过足够长的时间，总能读到这个写入的值。第三，对同一个地址的所有写入，所有核看到的先后次序都相同，这称为写串行化（write serialization）。没有第三条，两个核同时写同一个地址时，一个核可能认为最后留下的是 1，另一个核却认为是 2。

这三条是从程序员看到的行为出发的。把它们翻译成硬件必须维持的状态，是下面的单写多读不变式（single-writer, multiple-reader invariant），它说的是对任何一个缓存块，在任何时刻，要么只有一个核可以读写它，要么有若干个核可以读它但没有人可以写它。时间因此被划分成许多时期，每个时期要么是若干个核的只读时期，要么是一个核的读写时期。另外还有一条数据值不变式，要求每个时期开始时块的值，等于上一个读写时期结束时它最后被写入的值。

![对同一个缓存块，时间被分成只读时期和读写时期。读写时期里只有一个核持有这个块，其他核都没有它的有效副本。](fig/swmr.svg){width=88%}

不变式把一致性变成了可以检查的条件，也说明了协议要做什么，那就是在一个核要写之前，先让所有其他核的副本作废，把块的访问权限交给它。读写时期的开始点，也就是权限转移的那一刻，就是这个块上所有写入的串行化点。

## 监听总线与 MSI 协议

最简单的协议建立在一条所有核都能看见的总线上。每个缓存行的状态用三个值描述，这就是 MSI 协议的名字。无效（Invalid，I）表示这一行里没有可用的块。共享（Shared，S）表示这个块可能同时在多个缓存里，所有副本都与主存一致，只能读。已修改（Modified，M）表示只有这个缓存里有这个块，而且它比主存里的新，可以读也可以写。三个状态正好对应单写多读不变式，S 对应只读时期，M 对应读写时期。

一个核读写自己的缓存时，如果状态不允许，就要在总线上发出事务，让别的缓存知道。别的缓存一直在监听（snooping）总线，看到与自己持有的块相关的事务就按协议作出反应。需要三种事务。BusRd 用来读一个自己没有的块，希望得到一个只读副本。BusRdX 用来写一个自己没有的块，既要取得数据，又要让其他所有副本作废。BusUpgr 用在自己已经有只读副本、只想写的时候，因为数据已经在手里，只需要让别的副本作废，不必再传送数据。如果别的缓存里有已修改的副本，它必须把数据写回主存，再把自己的副本降级或作废，这个动作叫 Flush。

完整的状态转移如下。每一格的内容是动作，以及转移到的新状态。

| 当前状态 | 本核读 | 本核写 | 监听到 BusRd | 监听到 BusRdX | 监听到 BusUpgr |
|---|---|---|---|---|---|
| I | 发出 BusRd，转到 S | 发出 BusRdX，转到 M | 保持 I | 保持 I | 保持 I |
| S | 命中，保持 S | 发出 BusUpgr，转到 M | 保持 S | 转到 I | 转到 I |
| M | 命中，保持 M | 命中，保持 M | Flush，转到 S | Flush，转到 I | 不会发生 |

最后一格“不会发生”是因为 BusUpgr 只有持有 S 副本的核才会发出，此时不可能还有 M 副本。另一个需要补充的情形是替换。被替换的行如果是 M，要写回主存，S 的行直接丢弃，不通知任何人。

![MSI 协议的状态图。蓝色实线是本核读写引起的转移，深色虚线是监听到其他核的总线事务引起的转移。](fig/msi.svg){width=78%}

下面是实现。`State` 取代了原来的有效位和脏位。`bus` 实现上表中右边三列，发出事务的核 c 之外的每个核都查一遍自己的缓存，持有 M 副本的把数据写回主存，然后根据事务类型降级或作废。

```c
typedef enum { I, S, M } State;            // 无效、共享（只读）、已修改（独占且比主存新）
typedef struct { State state; uint32_t tag; uint64_t used; uint32_t data[BLOCK_WORDS]; } Line;
static Line cache[CORES][SETS][WAYS];
static uint32_t mem[MEM_WORDS];
static uint64_t now;
static long hits, misses, writebacks, flushes, snoops;
static long bus_rd, bus_rdx, bus_upgr;     // 三种总线事务各发生了多少次
```

```c
typedef enum { BUS_RD, BUS_RDX, BUS_UPGR } Bus;

// 核 c 在总线上发出一次事务，其余每个核的缓存都监听这个地址，按 MSI 协议作出反应。
static void bus(int c, Bus type, uint32_t addr) {
  if (type == BUS_RD) bus_rd++; else if (type == BUS_RDX) bus_rdx++; else bus_upgr++;
  for (int o = 0; o < CORES; o++) {
    if (o == c) continue;
    snoops++;                              // 每个其他核都要查一次标记
    Line *l = find(o, addr);
    if (!l) continue;
    if (l->state == M) {                   // 持有最新数据的核把块写回主存，请求者随后从主存取到新值
      memcpy(home(addr >> BLOCK_BITS), l->data, sizeof l->data);
      flushes++;
    }
    l->state = type == BUS_RD ? S : I;     // 别人要读，自己降为共享；别人要写，自己的副本作废
  }
}
```

我们假设总线事务是原子的，也就是一个事务从发出到所有缓存反应完毕，中间不会插入别的事务。这样在 `bus` 返回时，其他缓存的状态已经全部更新，请求者再从主存取数据，取到的就是最新的值。总线一次只处理一个事务，事务的先后次序就是写串行化的次序。真实的总线为了效率，事务不是原子的，缓存行还要有“已发出请求、正在等待”这类瞬态，协议的正确性因此难得多，这里不展开。

读和写的处理对应表的左边两列。写命中 S 状态的行时发出 BusUpgr，写缺失时发出 BusRdX，状态在事务之后都变成 M。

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
    if (l->state == S) bus(c, BUS_UPGR, addr);   // 自己有只读副本，只需要让别人作废，不用再取数据
  } else { misses++; bus(c, BUS_RDX, addr); l = fill(c, addr); }
  l->state = M;
  l->used = ++now;
  l->data[(addr >> 2) % BLOCK_WORDS] = value;
  check(addr);
}
```

函数末尾调用的 `check` 就是上一节的不变式，对被访问的块检查，已修改的副本最多一个，它存在时别的核都没有副本，所有共享的副本都与主存一致。违反时程序会直接断言失败，所以每一次测试运行都同时在检查协议的正确性。

```c
// 检查单写多读的不变式。对每个块，要么恰有一个核持有已修改的副本且别的核都没有副本，
// 要么所有副本都是共享的，并且与主存中的数据一致。
static void check(uint32_t addr) {
  int owners = 0, sharers = 0;
  for (int c = 0; c < CORES; c++) {
    Line *l = find(c, addr);
    if (!l) continue;
    if (l->state == M) owners++;
    else { sharers++; assert(!memcmp(l->data, home(addr >> BLOCK_BITS), sizeof l->data)); }
  }
  assert(owners == 0 || (owners == 1 && sharers == 0));
}
```

用同一个访存序列重新运行，核 0 读到的就是最新值 7。再看一个有来有回的例子，两个核交替访问地址 0x40，依次是核 0 读，核 1 读，核 0 写 1，核 1 读，核 1 写 2，核 0 读。

| 步骤 | 操作 | 总线事务 | 核 0 的状态 | 核 1 的状态 | 读到的值 |
|---|---|---|---|---|---|
| 1 | 核 0 读 | BusRd | S | I | 0 |
| 2 | 核 1 读 | BusRd | S | S | 0 |
| 3 | 核 0 写 1 | BusUpgr | M | I | |
| 4 | 核 1 读 | BusRd，核 0 Flush | S | S | 1 |
| 5 | 核 1 写 2 | BusUpgr | I | M | |
| 6 | 核 0 读 | BusRd，核 1 Flush | S | S | 2 |

模拟器给出的统计与这张表一致，共有 4 次 BusRd、2 次 BusUpgr、2 次 Flush。这个访问模式里，每次读都要先通过总线把对方修改过的块取回来，这就是共享数据的一致性成本。

## MESI 用独占状态省去一次总线事务

MSI 有一个浪费。一个核读一个只有它自己用的块，状态变成 S；接着它写这个块，要发出 BusUpgr。可是根本没有别的核有这个块，这次事务没有任何人需要听。程序里大部分数据是线程私有的，先读后写的模式又极为常见，所以这个多余的事务很值得省掉。

办法是增加一个状态，叫独占（Exclusive，E），表示这个块只有本缓存有，并且与主存一致。读缺失时，请求者要知道别的缓存里有没有这个块，总线上为此有一条“共享”信号线，任何一个持有副本的缓存都会拉高它。没有人拉高时，请求者把块放成 E；有人拉高就放成 S。E 状态的块被写时，可以直接变成 M，不发出任何总线事务。E 的块被别的核读时降为 S，被别的核写时作废，因为它与主存一致，所以都不用写回。

![MESI 协议的状态图。蓝色是新增的 E 状态和与它有关的转移，其余是 MSI 里已有的转移。](fig/mesi.svg){width=82%}

在代码里，`bus` 要多返回共享信号，读缺失时按它决定放成 S 还是 E，写命中 E 时只是计数，不调用 `bus`。`silent` 统计 E 悄悄变成 M 的次数。

```c
typedef enum { I, S, E, M } State;         // 无效、共享、独占（只有自己有，与主存一致）、已修改（独占且比主存新）
```

```c
// 核 c 在总线上发出一次事务，其余每个核的缓存都监听这个地址，按 MESI 协议作出反应。
// 返回值表示其他核里是否有这个块的副本，这是总线上的“共享”信号线。
static int bus(int c, Bus type, uint32_t addr) {
  int shared = 0;
  if (type == BUS_RD) bus_rd++; else if (type == BUS_RDX) bus_rdx++; else bus_upgr++;
  for (int o = 0; o < CORES; o++) {
    if (o == c) continue;
    snoops++;                              // 每个其他核都要查一次标记
    Line *l = find(o, addr);
    if (!l) continue;
    shared = 1;
    if (l->state == M) {                   // 持有最新数据的核把块写回主存，请求者随后从主存取到新值
      memcpy(home(addr >> BLOCK_BITS), l->data, sizeof l->data);
      flushes++;
    }
    l->state = type == BUS_RD ? S : I;     // 别人要读，自己降为共享；别人要写，自己的副本作废
  }
  return shared;
}
```

```c
uint32_t core_load(int c, uint32_t addr) {
  Line *l = find(c, addr);
  if (l) hits++;
  else { misses++; int shared = bus(c, BUS_RD, addr); l = fill(c, addr); l->state = shared ? S : E; }
  l->used = ++now;
  check(addr);
  return l->data[(addr >> 2) % BLOCK_WORDS];
}

void core_store(int c, uint32_t addr, uint32_t value) {
  Line *l = find(c, addr);
  if (l) {
    hits++;
    if (l->state == S) bus(c, BUS_UPGR, addr);   // 自己有只读副本，只需要让别人作废，不用再取数据
    else if (l->state == E) silent++;            // 独占的副本不需要通知任何人，直接变成已修改
  } else { misses++; bus(c, BUS_RDX, addr); l = fill(c, addr); }
  l->state = M;
  l->used = ++now;
  l->data[(addr >> 2) % BLOCK_WORDS] = value;
  check(addr);
}
```

测量两种协议在同一个访存序列上的总线事务数。核 0 先依次读 64 个各自独立的块，再依次写它们。MSI 需要 64 次 BusRd 加 64 次 BusUpgr，共 128 次事务。MESI 只需要 64 次 BusRd，64 次写都是 E 到 M 的悄悄转换，事务数减半。反过来，两个核都只读同样的数据时，所有块都落在 S，两种协议的事务数一样，都是 128 次。再看一个生产者和消费者来回传递数据的序列，核 0 写，核 1 读，重复 100 轮，MSI 和 MESI 都是第一轮 BusRdX 加 BusRd 共 2 次事务，之后每一轮 BusUpgr 加 BusRd 也是 2 次，总共 200 次。E 状态只对私有数据有帮助，对真正共享的数据没有帮助，而后者才是一致性开销的大头。

## 伪共享使一致性影响性能

一致性的单位是缓存块而不是变量。两个线程各自写自己的变量，如果这两个变量恰好落在同一个 64 字节的块里，对协议来说它们就是同一个数据，一个核写时要先让另一个核的副本作废，另一个核再写时又要把块抢回来，块在两个缓存之间来回传递，这称为伪共享（false sharing）。两个线程并没有共享任何数据，却互相拖慢。

![伪共享。两个线程各自递增 a 和 b，a 和 b 在同一个缓存块里时，块在两个核的缓存之间来回传递，相隔 64 字节时它们在不同的块里，互不影响。](fig/falseshare.svg){width=64%}

在真实的机器上测一下。`falseshare.c` 启动两个线程，分别用 `pthread_setaffinity_np` 固定在逻辑核 0 和逻辑核 1 上，各自对自己的计数器做五千万次原子递增。两个计数器相隔 d 字节，数组从块的起点对齐，所以 d 小于 64 时它们在同一块里，d 不小于 64 时在不同的块里。每个距离测五次，取最短的一次。

```c
static char area[256] __attribute__((aligned(64)));            // 从缓存块的起点开始

typedef struct { _Atomic uint64_t *counter; int cpu; } Job;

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

![两个线程递增各自的计数器，计数器的间距不同时每次递增的时间。同一个缓存块里的两个计数器慢了四倍多。数据来自 code/falseshare.csv。](fig/fsdata.svg){width=62%}

测量在一台 Google Cloud 上的 KVM 虚拟机里进行，处理器是 Intel Xeon 2.20 GHz（Broadwell 架构），有两个核、四个逻辑核，Linux 6.12，gcc 14.2，编译命令是 `gcc -std=c11 -O2 -pthread`。lscpu 报告逻辑核 0 和 1 属于不同的核，但虚拟机的逻辑核和物理核怎样对应由虚拟机监控器决定，我们无法确认。数据保存在 `code/falseshare.csv`，环境记录在 `code/machine.txt`。同一个块里的两个计数器，每次递增约 30 到 32 纳秒，相隔 64 字节以上时只有约 7 纳秒。把共享变量分到不同的块里，几乎消除了这个差距。这类程序的修补办法是填充（padding），也就是用对齐属性或者填充字段让每个线程独自使用的数据各占一个块。例如让各个线程把自己的部分和写进同一个数组里相邻的元素，就会遇到伪共享。这个程序的结果与机器有关，所以不在 `test.py` 里运行，测试只检查它能编译，并且检查数据文件与这里引用的结论一致。

## 目录协议不用广播

监听协议要求每个事务都被所有缓存看到。核数一多，总线就成了瓶颈，每次缺失还要打扰所有其他的缓存。目录协议（directory-based coherence）换了一条路，不广播，而是为主存里的每个块在一个叫目录（directory）的结构里存一项，记下谁有这个块的副本，缺失时只向目录发请求，由目录向真正需要通知的核发消息。

![目录协议。目录为主存里的每个块记录一个脏位和一个位向量，位向量的第 i 位表示核 i 是否有副本。](fig/directory.svg){width=80%}

目录项有两个字段。位向量 `sharers` 的每一位对应一个核，为 1 表示那个核有副本。脏位 `dirty` 为 1 表示只有一个核有副本，而且它修改过。缓存里的状态仍然是 MSI。每条消息各算一条，不区分它在网络上走多远。

```c
// 目录为主存里的每个块保存一项，记录哪些核有副本，以及唯一的副本是否被修改过。
typedef struct { uint32_t sharers; int dirty; } DirEntry;   // sharers 的第 i 位为 1 表示核 i 有副本
static DirEntry dir[BLOCKS];

// 核与目录之间交换的各种消息，以及每种消息发送过的次数
typedef enum { READ_REQ, WRITE_REQ, UPGRADE_REQ, INV, INV_ACK, FETCH, FETCH_INV, WB_DATA, DATA, GRANT,
               PUT_M, PUT_S, NMSG } Msg;
static const char *msg_name[NMSG] = { "read_req", "write_req", "upgrade_req", "inv", "inv_ack", "fetch",
                                      "fetch_inv", "wb_data", "data", "grant", "put_m", "put_s" };
static long msgs[NMSG];
static void send(Msg m) { msgs[m]++; if (m == INV || m == FETCH || m == FETCH_INV) probes++; }
```

读请求的处理分两种情况。脏位为 0 时，主存里的数据是最新的，目录把数据发给请求者，并在位向量里加上请求者，一共 2 条消息。脏位为 1 时，唯一的副本被某个核修改过，目录先向它发一条取回消息，持有者把数据发回目录，同时降为共享，目录再把数据转给请求者，一共 4 条消息。

```c
// 目录收到核 c 对 addr 所在块的读请求（c 没有副本）。
static void dir_read(int c, uint32_t addr) {
  DirEntry *d = &dir[addr >> BLOCK_BITS];
  send(READ_REQ);
  if (d->dirty) {                           // 唯一的副本被修改过，先向它的持有者要回最新数据
    int o = __builtin_ctz(d->sharers);
    Line *l = find(o, addr);
    send(FETCH);
    memcpy(home(addr >> BLOCK_BITS), l->data, sizeof l->data);
    send(WB_DATA);
    l->state = S;
    d->dirty = 0;
  }
  send(DATA);                               // 主存里的数据是最新的，回复给请求者
  d->sharers |= 1u << c;
}
```

![目录协议处理读请求时交换的消息。读一个被别的核修改过的块，目录要先取回数据，一共 4 条消息。](fig/dirread.svg){width=62%}

写请求要让其他所有副本作废。没有人修改过时，目录向位向量里每个其他核发一条作废消息，每个核回复一条确认，等到全部确认之后才把数据或者写权限交给请求者。如果另外有 k 个共享者，一次写缺失就是 2 加 2k 条消息，包括写请求、k 条作废、k 条确认和数据。请求者本来就有只读副本时，只发升级请求，目录回复授权，也是 2 加 2k 条。脏位为 1 时，目录向持有者发一条取回并作废的消息，数据经目录回到请求者，4 条消息。

```c
// 目录收到核 c 对 addr 所在块的写请求。have_copy 为真表示 c 已有只读副本，只需要升级权限。
static void dir_write(int c, uint32_t addr, int have_copy) {
  DirEntry *d = &dir[addr >> BLOCK_BITS];
  send(have_copy ? UPGRADE_REQ : WRITE_REQ);
  if (d->dirty) {                           // 唯一的副本在别的核手里，取回数据并让它作废
    int o = __builtin_ctz(d->sharers);
    Line *l = find(o, addr);
    send(FETCH_INV);
    memcpy(home(addr >> BLOCK_BITS), l->data, sizeof l->data);
    send(WB_DATA);
    l->state = I;
  } else {
    for (int o = 0; o < CORES; o++)         // 向所有其他共享者发送作废消息，并等它们逐一确认
      if (o != c && (d->sharers >> o & 1)) { send(INV); find(o, addr)->state = I; send(INV_ACK); }
  }
  send(have_copy ? GRANT : DATA);
  d->sharers = 1u << c;
  d->dirty = 1;
}
```

![目录协议处理写请求时交换的消息。写一个另有两个共享者的块，作废和确认各有两条，一共 6 条消息。](fig/dirwrite.svg){width=78%}

替换也要通知目录，否则位向量里会留下已经没有副本的核，之后无谓地向它们发作废消息。被替换的块是 M 时发写回消息，是 S 时发一条通知。模拟器每次访问之后都检查目录项与各缓存的实际状态一致，测试对每一种请求都核对了消息数，包括有 1 到 6 个共享者的写缺失和升级。

目录协议的好处可以直接测出来。让 8 个核各写自己的 64 个块，互不相干。监听协议下，每次事务都要让其余 7 个核的缓存各查一次标记，512 次事务共 3584 次查找。目录协议下，每次缺失只有 2 条消息，没有任何一条打到别的核的缓存上。代价在另一边，位向量需要每个块多保存和核数一样多的位，64 字节的块有 512 位，8 个核时增加不到 2%，64 个核时约 13%，256 个核约 50%，1024 个核则超过 200%。大规模系统因此用有限个指针代替完整的位向量，或者按核组粗粒度记录。目录协议还让不同核访问同一个地址的延迟不再相同，内存分布在各个节点旁边，本地的快、远处的慢，这样的系统称为非一致内存访问（NUMA）。

## 设备与 DMA 的一致性

缓存一致性不只是核与核之间的事。设备做 DMA 时，直接读写主存，不经过处理器的缓存，于是出现和多核同样的两种不一致。设备把新数据写进主存，处理器缓存里同一块的旧副本没有作废，处理器之后会读到旧数据。反过来，处理器刚改过一个块，最新的内容还在写回缓存里，设备从主存读，读到的是旧数据。

![设备的 DMA 绕过处理器的缓存。蓝色是设备和它带来的两种不一致。](fig/dma.svg){width=95%}

有两类解法。第一类由软件维护，设备写入之前，驱动先把对应的缓存块作废；设备读取之前，驱动先把它们写回主存；或者把缓冲区所在的页标成不可缓存。这要求处理器提供维护缓存的指令，RISC-V 的 Zicbom 扩展提供 cbo.clean、cbo.flush 和 cbo.inval，Arm 也有对应的指令。第二类由硬件维护，做法是让设备像一个核一样接在一致性互连上，它的读写也会被缓存监听，Intel 的 DDIO 还让设备的写直接进入末级缓存。x86 的 PC 平台上，DMA 默认就是一致的，嵌入式 SoC 里许多设备并不接在一致性互连上，驱动必须自己维护。

同类的问题还有指令缓存。取指不参与数据缓存的一致性协议，一段刚被 store 指令写入的代码，指令缓存里可能还是旧的。x86 由硬件保证自修改代码的正确，RISC-V 要求软件在写完代码之后执行 `fence.i`。设备寄存器则是另一类必须绕过缓存的路径，因为读寄存器有副作用，把它缓存起来，轮询就会一直读到旧值，所以这样的地址必须标成不可缓存。

## 顺序一致性

缓存一致性只管同一个地址。一致性协议保证每个地址上的写有统一的次序，但没有说不同地址上的读写在别的核看来是什么次序。内存一致性模型（memory consistency model）规定的就是后一件事。最强的模型是 Lamport 在 1979 年给出的顺序一致性（sequential consistency，SC），它要求多处理器的任何一次执行结果，都等同于把所有核的操作排成某一个串行的次序执行的结果，而且每个核自己的操作在这个次序里保持程序次序。可以想象成内存前面有一个开关，一次只放行一个核的一次访存。

用 SB 石蕊测试（litmus test，几行指令加上一个“这个结果能出现吗”的问题）来观察。x 和 y 初始都是 0，核 0 执行 x = 1 然后读 y 得到 r1，核 1 执行 y = 1 然后读 x 得到 r2。四条指令保持各自的程序次序，一共有 6 种交错。

![SB 测试的全部 6 种交错。蓝色是核 1 的指令。结果只有三种，没有 r1 和 r2 同时为 0 的情形，因为总有一个核的写先于另一个核的读。](fig/sc.svg){width=84%}

直觉上，两个读里至少有一个会看到对方的写，因为总有一个写先发生。这是顺序一致的结果。但顺序一致的硬件实现代价很高，每个写都要等到所有副本作废，才能让下一条访存开始，缓存的优势就丢了。所以现代的处理器都放松了某些次序。

## 存储缓冲与 SB 测试

写缺失需要先取得块的所有权，可能要上百个周期。处理器不愿意干等，在核和缓存之间放一个先进先出的存储缓冲（store buffer）。写指令执行后，值先进入缓冲，核马上执行后面的指令，缓冲里的写再在后台依次写进缓存。核自己的读要先在缓冲里按地址从新到旧查找，找到就直接取用，这叫存储转发（store forwarding），保证核总能看到自己刚写的值。其他核看不到缓冲里的内容，只有写进缓存之后才对它们可见。

![存储缓冲。写先进入缓冲，再按先进先出的次序写进缓存，读可以越过缓冲直接读缓存。](fig/sb.svg){width=34%}

在模拟器里加入存储缓冲，用的是 MESI 的缓存，在它之上包一层。`m4.c` 直接包含 `m2.c`，增加存储缓冲、读指令查缓冲的 `load`，以及把缓冲最老的一项写进缓存的 `drain`。写指令在有缓冲时只是进入缓冲。

```c
// 每个核有一个先进先出的存储缓冲，存放已经执行但还没有写进缓存的写操作
enum { BUF = 4 };
typedef struct { uint32_t addr, value; } Entry;
static struct { Entry e[BUF]; int n; } sb[CORES];
static int use_buffer;
static int pc[CORES];                       // 每个核下一条要执行的指令
static uint32_t reg[CORES];                 // 每个核的读指令的结果，r1 和 r2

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

要观察所有可能的结果，需要穷举调度。模拟器把每个核执行下一条指令，以及每个核的存储缓冲排空一项，都当作一个事件，用深度优先搜索遍历所有可以发生的事件序列。每走一步就从初始状态把已有的路径重放一遍，不需要保存机器状态，然后看下一步有哪些事件可以发生，没有事件可发生时一次执行结束，记录两个读的结果。

```c
// 事件 2c 是核 c 执行下一条指令，事件 2c+1 是核 c 的存储缓冲排空一项。
static int enabled(int ev) {
  int c = ev / 2;
  return ev % 2 ? sb[c].n > 0 : pc[c] < LEN && sb[c].n < BUF;
}

static void run(const int *path, int len) {         // 从初始状态出发，依次发生 path 中的事件
  memset(cache, 0, sizeof cache); memset(mem, 0, sizeof mem);
  memset(sb, 0, sizeof sb); memset(pc, 0, sizeof pc); memset(reg, 0, sizeof reg);
  for (int i = 0; i < len; i++) { if (path[i] % 2) drain(path[i] / 2); else exec(path[i] / 2); }
}

static int outcome[2][2];                           // 每种 (r1, r2) 出现在多少种调度里

// 深度优先枚举所有调度，每走一步都重放一遍已有的路径，再看下一步有哪些事件可以发生。
static void explore(int *path, int depth) {
  int next[2 * CORES], n = 0;
  run(path, depth);
  for (int ev = 0; ev < 2 * CORES; ev++) if (enabled(ev)) next[n++] = ev;
  if (n == 0) { outcome[reg[0]][reg[1]]++; return; }   // 所有指令都执行完，缓冲也排空了
  for (int i = 0; i < n; i++) { path[depth] = next[i]; explore(path, depth + 1); }
}
```

`./m4 sc` 不用存储缓冲，写直接进入缓存，一共有 6 种调度，结果与上一节的图一致，(r1, r2) 为 (0, 1) 一次，(1, 0) 一次，(1, 1) 四次，没有 (0, 0)。`./m4 buffer` 打开存储缓冲后调度增加到 80 种，其中有 18 种得到 r1 和 r2 都是 0，原因是两个核都先把写放进缓冲，读缓存时对方的写还没有写进来，两个读都得到 0。这是一致性协议完全正确的情况下出现的，每个缓存、每个地址上的写都是串行的，改变的只是读与自己前面写的相对次序。

![SB 测试里两个核的读都先于对方的写进入缓存，两次读都得到 0。](fig/sbtime.svg){width=80%}

## 在真实机器上运行 SB 测试

真实机器上也能看到这个结果。`sb.c` 用 C11 的原子操作和 pthread 实现同一个测试。两个线程固定在不同的核上，每一轮用自旋屏障同时出发，线程 0 执行 x = 1 然后读 y，线程 1 执行 y = 1 然后读 x，两次读都得到 0 的轮数就是要数的次数。每一轮用一组新的变量，x 和 y 各占一个缓存块。为了排除无关的因素，第一种写法的原子操作都用宽松的内存序（memory_order_relaxed），它只保证操作本身是原子的，不规定与别的访存之间的次序。后面两种写法在同样的写和读之间加入屏障，下一节再解释。三个函数的参数 `mine` 是线程自己写的变量，`theirs` 是对方写的变量。

```c
// 下面三种写法都先把 1 写进自己的变量 mine，再读对方的变量 theirs，返回读到的值
static int relaxed(_Atomic int *mine, _Atomic int *theirs) {
  atomic_store_explicit(mine, 1, memory_order_relaxed);
  return atomic_load_explicit(theirs, memory_order_relaxed);
}
static int fenced(_Atomic int *mine, _Atomic int *theirs) {
  atomic_store_explicit(mine, 1, memory_order_relaxed);
  atomic_thread_fence(memory_order_seq_cst);                   // 屏障使写对所有核可见之后才执行后面的读
  return atomic_load_explicit(theirs, memory_order_relaxed);
}
static int seq_cst(_Atomic int *mine, _Atomic int *theirs) {
  atomic_store(mine, 1);                                       // 默认的内存序就是顺序一致
  return atomic_load(theirs);
}
```

两个线程每一轮都在自旋屏障处等对方，两边都到了才继续，这样写和读在两个核上几乎同时发生。

```c
  for (int i = 0; i < ITER; i++) {
    atomic_fetch_add(&arrived, 1);                             // 自旋屏障，两个线程都到了才开始这一轮
    while (atomic_load(&arrived) < 2 * (i + 1)) ;
    Cell *c = &cells[i];
    result[j->me][i] = (unsigned char)(j->me == 0 ? j->body(&c->x, &c->y) : j->body(&c->y, &c->x));
  }
```

每种写法做 5 次、每次 40 万轮，共 200 万轮。数据保存在 `code/sb.csv`，环境与伪共享实验相同，记录在 `code/machine.txt`。

![三种写法下 r1 和 r2 都为 0 的次数，每根柱是 40 万轮里的次数。宽松的原子操作五次测量里都出现了，共 21550 次，约占 1.1%，另外两种写法一次也没有出现。](fig/sbdata.svg){width=88%}

宽松的写法里，两次读都得到 0 的情形出现了 21550 次。编译出的代码正是普通的 mov 存储接着 mov 读取，没有任何屏障。x86 的核有存储缓冲，写进入缓冲后读马上执行，两次读都发生在对方的写进入缓存之前。这与上面的模拟一致。需要说明的是，我们只有 x86 的机器。ARM 和 RISC-V 允许更多的重排，在它们上还能观察到别的石蕊测试的反直觉结果，但本小节没有在这样的机器上测量。

## 内存屏障

要排除这个结果，需要告诉硬件，读不能越过它前面的写。内存屏障（memory fence）就是做这件事的指令。执行屏障的核要等屏障之前的所有访存完成，才开始屏障之后的访存。对存储缓冲来说，意思是屏障要等缓冲排空，也就是前面所有的写都已进入缓存、对别的核可见之后，后面的读才能执行。

![屏障。核在屏障处等待存储缓冲排空，缓冲里的写进入缓存之后，后面的读才能执行。](fig/fence.svg){width=80%}

模拟器里，`m5.c` 在每个核的写和读之间插入一条屏障指令。屏障本身不做什么，只是在 `enabled` 里规定，缓冲没有排空的时候，这个核的屏障不能执行。

```c
typedef struct { int kind; uint32_t addr; uint32_t value; } Op;      // 读指令的 value 和屏障的 addr、value 不用
enum { X = 0x100, Y = 0x200, LEN = 3 };                             // x 和 y 在不同的缓存块里
static const Op prog[CORES][LEN] = {
  { { STORE, X, 1 }, { FENCE, 0, 0 }, { LOAD, Y, 0 } },                   // 核 0 执行 x = 1; fence; r1 = y;
  { { STORE, Y, 1 }, { FENCE, 0, 0 }, { LOAD, X, 0 } },                   // 核 1 执行 y = 1; fence; r2 = x;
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

有存储缓冲时，`./m5 buffer` 的 70 种调度里，r1 和 r2 都是 0 的情形一次也没有出现。真实机器上的 `fenced` 写法就是在写和读之间加 `atomic_thread_fence(memory_order_seq_cst)`，gcc 14.2 把它编译成一条带 lock 前缀的指令，在 x86 上它和 MFENCE 一样是全屏障。第三种写法 `seq_cst` 把写和读都用默认的顺序一致的原子操作，编译器把写编译成 xchg，同样隐含屏障。实测里这两种写法在 200 万轮里一次 r1 和 r2 都是 0 的情形也没有出现。

屏障常被误解为“让所有线程立刻看到最新的值”，其实它不向任何别的线程推送数据，它只让执行屏障的这个核停下来等待。要让两个线程的次序得到保证，通常两边都需要屏障或者成对的获取和释放操作，只在一边加是不够的。

## 各种体系结构的内存模型

不同的体系结构放松的次序不同。可以按对不同地址的两次访存分四类，也就是先写后读、先写后写、先读后读和先读后写。顺序一致一类都不放松。x86 采用的模型叫 x86-TSO（total store order），它只允许先写后读被打乱，也就是存储缓冲带来的那一种，别的核看到的所有写仍然有统一的次序。ARMv8 和 RISC-V 的 RVWMO（RISC-V weak memory ordering）则允许四类全部被打乱，只保证单个核看起来按程序次序执行、有地址依赖和数据依赖的访存保持次序，其余的次序由程序员用屏障或者带获取、释放语义的指令加上。

![各种内存模型对不同地址的两次访存允许哪些次序被打乱。](fig/models.svg){width=100%}

最后两行把石蕊测试的结果联系起来。SB 测试在 x86、ARM、RISC-V 上都可能出现 r1 和 r2 都是 0。消息传递（MP）测试里，核 0 先写数据再写标志，核 1 先读标志再读数据，读到新标志和旧数据在 x86 上不会发生，因为写和写、读和读的次序都保持，但在 ARM 和 RISC-V 上会发生，所以这类程序在 ARM 上必须配屏障或者获取和释放操作。加强次序的手段各家不同，x86 有 MFENCE 和带 lock 前缀的指令，ARM 有 DMB 系列屏障和 LDAR、STLR 这对获取和释放指令，RISC-V 有 fence 指令和原子指令上的 aq、rl 位。RISC-V 还有可选的 Ztso 扩展，让实现提供与 TSO 相同的模型。三种体系结构的写对其他核都是同时可见的，不会出现不同的核看到不同的写入次序，这和更早的 ARMv7、POWER 不一样。

编译器的重排比硬件更激进。一段用普通变量写的 C 代码，经过优化后，即使在 x86 上也可能出现 SB 的结果，甚至更多。所以内存模型是语言和硬件两层的约定，C11 的原子操作和内存序（memory_order）就是语言层给程序员的接口，见 5.1.4。

## 参考来源

- Carnegie Mellon University 15-418/618《Parallel Computer Architecture and Programming》：缓存一致性（监听式和目录式）与内存一致性各讲。
- ETH Zürich《Computer Architecture》：Cache Coherence 与 Memory Ordering (Memory Consistency) 两讲。
- UC Berkeley CS61C《Great Ideas in Computer Architecture》：MIMD 架构一讲与课程笔记中的 Cache Coherence 一节。
- MIT 6.5840《Distributed Systems》客座讲义《Go's Memory Model》：硬件内存模型一节中的 x86-TSO、ARM 与石蕊测试。
- 南京大学《操作系统：设计与实现》：多处理器编程一讲中的宽松内存模型与小测试部分。
- Daniel J. Sorin、Mark D. Hill 和 David A. Wood，《A Primer on Memory Consistency and Cache Coherence》，第 2 版，Morgan & Claypool，2020。
- John L. Hennessy 和 David A. Patterson，《Computer Architecture: A Quantitative Approach》，第 5 章 “Thread-Level Parallelism”。
- Leslie Lamport，“How to Make a Multiprocessor Computer That Correctly Executes Multiprocess Programs”，IEEE Transactions on Computers，1979，顺序一致性的定义。
- L. M. Censier 和 P. Feautrier，“A New Solution to Coherence Problems in Multicache Systems”，IEEE Transactions on Computers，1978，目录协议的来源。
- Mark S. Papamarcos 和 Janak H. Patel，“A Low-Overhead Coherence Solution for Multiprocessors with Private Cache Memories”，ISCA 1984，独占状态的来源。
- William J. Bolosky 和 Michael L. Scott，“False Sharing and its Effect on Shared Memory Performance”，USENIX SEDMS IV，1993。
- Peter Sewell、Susmit Sarkar、Scott Owens、Francesco Zappa Nardelli 和 Magnus O. Myreen，“x86-TSO: A Rigorous and Usable Programmer's Model for x86 Multiprocessors”，Communications of the ACM，2010。
- Christopher Pulte 等，“Simplifying ARM Concurrency: Multicopy-Atomic Axiomatic and Operational Models for ARMv8”，POPL 2018。
- Jade Alglave、Luc Maranget 和 Michael Tautschnig，“Herding Cats: Modelling, Simulation, Testing, and Data Mining for Weak Memory”，ACM Transactions on Programming Languages and Systems，2014，石蕊测试的方法。
- Intel《64 and IA-32 Architectures Software Developer's Manual》第 3A 卷第 8.2 节 “Memory Ordering”；《Arm Architecture Reference Manual for A-profile Architecture》的内存模型一章；《The RISC-V Instruction Set Manual, Volume I: Unprivileged ISA》中 RVWMO 与 Ztso 两章，以及特权架构手册之外的 Zicbom 扩展说明。
- Jeff Preshing，“Memory Reordering Caught in the Act”，2012，在真实机器上观察存储缓冲重排的实验。

本小节的图均为本书自绘，源文件在 `fig/` 目录，代码和测量数据在 `code/` 目录。
