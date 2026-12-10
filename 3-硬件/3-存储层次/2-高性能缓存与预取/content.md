# 高性能缓存与预取

上一小节的模拟器每次访存只做一件事：查缓存，命中记 4 个周期，缺失记 116 个周期，再把这些数字加起来。这样算账隐含着一个假设，处理器每次访存都要等数据回来才能继续。真实的处理器并不这样笨拙。一次缺失要上百个周期，而后面的许多访存并不依赖它的结果，完全可以趁这段时间发出去，让多次缺失在时间上重叠。如果还能在程序用到数据之前就把它取进缓存，缺失就根本不会让处理器等待。

本小节在上一小节最终的模拟器上继续扩展，沿着两个问题往下走：缺失发生了，怎样让处理器少等一些；缺失还没有发生，能不能提前取来。我们先给模拟器加入时间，然后依次加入非阻塞缓存与缺失状态保持寄存器（miss status holding register，MSHR）和受害者缓存（victim cache），并用图和文字说明关键字优先、提前重启以及多体与流水化的缓存。接着让两个核共享末级缓存，观察它们怎样互相干扰，用按路划分消除干扰，再看把缓存换成由软件管理的便笺存储（scratchpad memory）是什么样子。最后讲预取：先定义衡量预取的三个指标，再实现下一行预取、以指令地址为索引的步长预取和流预取，分别测量覆盖率和准确率，并用文字说明预取的控制。缓存一致性见 3.3.3，虚拟地址的翻译见 3.3.4。

## 给模拟器加上时间

上一小节把每次访存的延迟加起来得到总时间，这等价于假设处理器等每次访存完成才发下一次。要研究缺失之间的重叠，就必须知道每次访存在哪个时刻发出、哪个时刻完成，所以模拟器需要一条时间轴。

先扩充访存记录。除了读写和地址，每一项再带上三样东西。第一是核的编号，让两个核共享缓存时用。第二是发出这次访存的那条指令的地址，称为 PC（program counter）。同一个循环里不同的访存指令有不同的 PC，同一条指令每次执行的 PC 都一样，预取器可以拿它区分不同的访问流。第三是标志 `dep`，为 1 表示这次访存的地址要用到上一次访存读出的数据，例如沿着链表走，下一个结点的地址存放在上一个结点里，这样的访存无论如何不能提前发出。

```c
typedef struct {
  int core;           // 发出这次访存的核的编号
  int is_write;       // 1 表示写，0 表示读
  uint32_t addr;      // 被访问的字节地址
  uint32_t pc;        // 发出这次访存的那条指令的地址
  int dep;            // 为 1 表示这次访存的地址要用到上一次访存读出的数据
} Access;
```

生成访存记录的 `trace.c` 照旧，每次访存都通过 `emit` 发出，由它填上核的编号。朴素矩阵乘法里读 A、读 B、写 C 是三条不同的指令，我们给它们各取一个固定的 PC，即 0x100、0x104 和 0x108。

```c
// 发出一次访存。pc 区分程序里不同的访存指令，dep 表示地址依赖上一次访存的结果。
static void emit(int is_write, uint32_t pc, uint32_t addr, int dep) {
  Access a = { trace_core, is_write, addr, pc, dep };
  trace_sink(&a);
}
```

```c
// 三个矩阵首尾相接，依次存放在地址 0、n*n*8、2*n*n*8 处。三条访存指令的地址分别是 0x100、0x104、0x108。
void trace_matmul(int n) {
  uint32_t A = 0, B = n * n * ELEM, C = 2 * n * n * ELEM;
  for (int i = 0; i < n; i++)
    for (int j = 0; j < n; j++) {
      for (int k = 0; k < n; k++) {      // sum += A[i][k] * B[k][j]
        emit(LOAD, 0x100, at(A, n, i, k), 0);
        emit(LOAD, 0x104, at(B, n, k, j), 0);
      }
      emit(STORE, 0x108, at(C, n, i, j), 0);   // C[i][j] = sum
    }
}
```

时间模型是这样的。处理器按程序顺序发出访存，相邻两次发出之间至少相隔 `gap` 个周期，代表两次访存之间处理器要做的其他运算，默认是 1 个周期。一次访存在时刻 t 发出，在 t 加上缓存算出的延迟的时刻完成。`dep` 为 1 的访存只能在上一次访存完成之后发出。阻塞缓存（blocking cache）还有一条规则，处理器要等这次访存完成才发下一次。

```c
static int gap;                                // 处理器发出相邻两次访存之间至少相隔的周期数
static uint64_t next_issue;                    // 处理器下一次最早可以发出访存的时刻
static uint64_t last_done;                     // 上一次访存完成的时刻

void sim_init(void) { gap = param("GAP", 1); }

void cache_access(const Access *a) {
  accesses++;
  uint64_t issue = next_issue;
  if (a->dep && issue < last_done) issue = last_done;     // 地址要等上一次访存读出的数据
  uint64_t done = issue + access_level(0, a->addr, a->is_write, 1);
  last_done = done;
  next_issue = issue + gap;
  if (next_issue < done) next_issue = done;               // 阻塞缓存：处理器要等这次访存完成
}
```

`access_level` 与上一小节的 c6.c 完全相同，所以阻塞缓存的结果与上一小节一致，`test.py` 检查了这一点：按行遍历 256×256 的矩阵平均每次访存 18.0 个周期，朴素矩阵乘法 10.2251 个周期，分块矩阵乘法 4.2373 个周期，平均访存时间的公式依然成立。

![时间模型。阻塞缓存让处理器等每次访存完成才发下一次，非阻塞缓存让缺失的访存在时间上重叠，蓝色是下一步要加入的非阻塞行为。](fig/timeline.svg){width=90%}

## 非阻塞缓存与 MSHR

阻塞缓存的毛病在图的上半部分很清楚：一次缺失占着处理器上百个周期。非阻塞缓存（non-blocking cache）让缓存在处理缺失的同时继续接受新的访问。缺失期间到来的访问如果命中，可以立刻返回，称为缺失下命中（hit under miss）。如果也缺失，可以同时发出，称为缺失下缺失（miss under miss），它让多个上百周期的等待叠在一起，这种重叠称为访存级并行（memory-level parallelism）。

做到这一点，缓存必须记住每一次还没完成的缺失，这个结构就是 MSHR，每一项对应一次进行中的缺失，记录要取的块和数据到达的时刻。它要处理三种情形。访问缺失，而这个块不在任何一项里，就分配一个空闲的 MSHR，向下一级发出请求，称为主缺失（primary miss）。访问的块已经在某一项里，说明它在路上，就不再发请求，只等同一份数据到达，称为次缺失（secondary miss），也就是并入（merge）。需要分配而所有 MSHR 都被占用，处理器只能停顿，直到最早的一次缺失完成。

模拟器里有一个细节。我们在缺失发生的那一刻就把块写进了标记数组，这样省事，但此时数据实际上还没到，所以对同一个块的后续访问，即使在标记数组里找到了，也要先问它是不是还在 MSHR 里，是的话就并入那次缺失，完成时刻是数据到达的时刻。

```c
typedef struct { uint32_t block; uint64_t done; } Mshr;   // 一次缺失：取哪个块，数据何时到达
enum { MSHR_MAX = 32 };
static Mshr mshr[MSHR_MAX];
static int nmshr;                              // MSHR 的个数，0 表示阻塞缓存

// 这个块是否有一次尚未完成的缺失
static Mshr *pending(uint32_t block) {
  for (int i = 0; i < nmshr; i++)
    if (mshr[i].done > cycle && mshr[i].block == block) return &mshr[i];
  return NULL;
}
```

```c
// 取一个空闲的 MSHR。全部被占用时，处理器停顿到最早的一次缺失完成。
static Mshr *allocate(void) {
  Mshr *e = &mshr[0];
  for (int i = 1; i < nmshr; i++)
    if (mshr[i].done < e->done) e = &mshr[i];
  if (e->done > cycle) cycle = e->done;
  return e;
}
```

```c
      Mshr *m = lvl == 0 && nmshr ? pending(block) : NULL;
      if (m) {                                 // 这个块已经在路上：并入那次缺失，等它的数据到达
        merged++;
        int wait = (int)(m->done - cycle);
        return wait > c->hit_time ? wait : c->hit_time;
      }
```

```c
  if (demand) c->misses++;
  Mshr *e = lvl == 0 && nmshr ? allocate() : NULL;
  if (victim->valid && victim->dirty)          // 脏块写入下一级；写缓冲吸收这部分时间
    access_level(lvl + 1, (victim->tag * c->sets + index) << BLOCK_BITS, 1, 0);
  int t = c->hit_time + access_level(lvl + 1, addr, 0, demand);   // 缺失时到下一级取块
  victim->valid = 1;
  victim->dirty = is_write;
  victim->tag = tag;
  victim->used = now;
  if (e) { e->block = block; e->done = cycle + t; }
```

第一段是 MSHR 的表项和查询某个块是否在路上的函数，第二段在没有空闲项时推后处理器的发出时刻。第三段在命中的路径上，只有 L1 有 MSHR，所以条件里有 `lvl == 0`。第四段在缺失的路径上，缺失时先取一个 MSHR，取回块之后填入块号和到达时刻。

还要给时间模型再加一条限制：处理器不能无限地向前发出访存，乱序处理器靠重排序缓冲区（reorder buffer）容纳尚未完成的指令，装满就不能再前进。我们用窗口表示它，处理器最多比最老的未完成的访存多发出 `WINDOW` 次，默认取 32。`cache_access` 把最近各次访存的完成时刻存在一个环形数组里，发出一次访存之前先等最老的那一次完成。

```c
static int gap;                                // 处理器发出相邻两次访存之间至少相隔的周期数
static uint64_t next_issue;                    // 处理器下一次最早可以发出访存的时刻
static uint64_t last_done;                     // 上一次访存完成的时刻
enum { WINDOW_MAX = 256 };
static uint64_t window[WINDOW_MAX];            // 最近各次访存的完成时刻，循环使用
static int nwindow, wpos;                      // 处理器最多比最老的未完成访存多发出 nwindow 次

void sim_init(void) {
  gap = param("GAP", 1);
  nmshr = param("MSHRS", 16);
  nwindow = param("WINDOW", 32);
}
```

```c
void cache_access(const Access *a) {
  accesses++;
  cycle = next_issue;
  if (cycle < window[wpos]) cycle = window[wpos];         // 窗口已满：要等最老的一次访存完成
  if (a->dep && cycle < last_done) cycle = last_done;     // 地址要等上一次访存读出的数据
  int latency = access_level(0, a->addr, a->is_write, 1);   // 全部 MSHR 被占用时，这里会推后 cycle
  uint64_t done = cycle + latency;
  last_done = done;
  window[wpos] = done;
  wpos = (wpos + 1) % nwindow;
  if (done > finish) finish = done;
  next_issue = cycle + gap;
  if (!nmshr && next_issue < done) next_issue = done;     // 阻塞缓存：处理器要等这次访存完成
}
```

下面检验它。按行遍历 256×256 的矩阵共有 8192 个块，每个块的第一次访问缺失，要 4+12+100＝116 个周期，其余 7 次并入这次缺失。窗口足够大时只有 MSHR 的个数限制重叠，每个块需要的时间是 116 除以 MSHR 个数，但不会少于处理器发出 8 次访存的 8 个周期。表的第二列正是这样，总周期数约是 8192 乘以这个时间，16 个 MSHR 时比 8192 乘以 8 略多，是因为最后一次缺失完成还要多等 116 个周期。第三列是默认窗口 32 的结果：窗口只容纳 4 个块的 32 次访存，MSHR 多于 4 个之后不再有帮助，窗口成了新的瓶颈。

| MSHR 个数 | 窗口为 256 次访存时的总周期数 | 窗口为 32 次访存时的总周期数 |
|---|---|---|
| 0（阻塞缓存） | 1179648 | 1179648 |
| 1 | 950272 | 950272 |
| 2 | 475144 | 475144 |
| 4 | 237592 | 237592 |
| 8 | 118840 | 237592 |
| 16 | 65644 | 237592 |

![非阻塞缓存的 MSHR。缺失时分配一项，同一个块再次被访问时并入已有的项，只有新的缺失才向下一级发出请求。蓝色是这一步新加入的部分。](fig/mshr.svg){width=88%}

重叠只对相互独立的访存有用。128×128 的朴素矩阵乘法在非阻塞缓存上从 43054784 个周期降到 4478986，快 9.6 倍。而沿着随机的环做指针追逐，每一步的地址取决于上一步读出的数据，`dep` 为 1，阻塞与非阻塞缓存的总周期数完全相同，都是 569600。缓存只能不浪费并行的机会，没有并行时无能为力。

## 关键字优先与提前重启

非阻塞缓存让多次缺失重叠，另一类技术缩短一次缺失本身。一个 64 字节的块要经过窄得多的存储器接口分几拍传来，设每拍 8 字节，整块要 8 拍。可是引起缺失的指令往往只要块里的一个字，让它等整块到齐是浪费。

关键字优先（critical word first）让下一级先传处理器要的那个字，再传其余的字，顺序在块内回绕，要第 5 个字时先到的是第 5 个字，最后回绕到第 1 到第 4 个字。提前重启（early restart）不改变传输顺序，只是缓存一收到要的字就把它交给处理器，不等整块到齐。前者收益更大，因为要的字总是第一个到，后者只在要的字靠前时才省时间。

![缺失的块由 8 个字依次传来，处理器需要第 5 个字。整块到齐后再重启要等 8 拍，提前重启等 5 拍，关键字优先只等 1 拍。](fig/cwf.svg){width=80%}

块越大、接口越窄，收益越明显。代价是缓存的控制逻辑要在块还没填完时就响应处理器，紧接着对同一块的另一次访问仍要等，这正是 MSHR 处理的次缺失。我们的模拟器把整个块当作一个整体，只有一个到达时刻，不能模拟这两项技术。

## 受害者缓存

回到冲突缺失。直接映射缓存里索引相同的两个块会互相挤走，提高相联度能解决，但每提高一倍就多一套标记比较器，命中时间也变长。受害者缓存（Jouppi 在 1990 年提出）用很小的代价取得相近的效果：在直接映射的 L1 旁放一个只有几项的全相联缓冲，专门存放刚被 L1 换出的块。L1 缺失时先查它，命中就把这个块与 L1 里本该被替换的那一行对调，只比普通命中多花一个周期，也缺失才去下一级。两个互相挤压的块因此轮流待在 L1 和缓冲里，不再被扔回下一级。

![受害者缓存。L1 换出的块先进入这个小型的全相联缓冲，L1 缺失时先查它，命中则两者对调。蓝色是这一步新加入的部分。](fig/victim.svg){width=85%}

实现有两处改动。一是换出一个块的处理抽成函数：第 0 级换出的块先放进受害者缓存，缓存满了就挤出最久未用的一项，被挤出的块和别的层换出的块一样，是脏的就写入下一级。受害者缓存全相联，没有索引，它的“标记”就是整个块号，所以复用同一个 `Line` 结构。二是 L1 缺失时先查受害者缓存。

```c
// 第 lvl 级缓存换出了块 block（old 是它原来所在的行）。第 0 级先把它放进受害者缓存，
// 受害者缓存全相联，所以那里的标记就是整个块号，满了就挤出最久未用的一项。
// 被挤出的块和其他级换出的块一样，脏的要写入下一级。
static void evict(int lvl, Line old, uint32_t block) {
  if (!old.valid) return;
  if (lvl == 0 && nvictim) {
    Line *v = &victim_lines[0];
    for (int i = 1; i < nvictim; i++)
      if (victim_lines[i].used < v->used) v = &victim_lines[i];
    Line out = *v;
    *v = (Line){ .valid = 1, .dirty = old.dirty, .tag = block, .used = now };
    old = out;
    block = out.tag;
    if (!old.valid) return;
  }
  if (old.dirty) access_level(lvl + 1, block << BLOCK_BITS, 1, 0);
}
```

```c
  if (lvl == 0 && nvictim) {                   // 在受害者缓存里找：命中就和 L1 里要被替换的行对调
    for (int i = 0; i < nvictim; i++) {
      Line *v = &victim_lines[i];
      if (v->valid && v->tag == block) {
        victim_hits++;
        Line old = *victim;
        *victim = *v;                              // 受害者缓存里的块进入 L1
        victim->tag = tag;
        victim->dirty |= is_write;
        victim->used = now;
        *v = old;                                  // L1 里原来的块进入受害者缓存
        v->tag = old.tag * c->sets + index;        // 它的标记是整个块号
        v->used = now;
        return c->hit_time + VICTIM_TIME;
      }
    }
  }
```

```c
  if (demand) c->misses++;
  Mshr *e = lvl == 0 && nmshr ? allocate() : NULL;
  evict(lvl, *victim, victim->tag * c->sets + index);   // 脏块写入下一级；写缓冲吸收这部分时间
```

受害者缓存命中算一次命中，不计为 L1 缺失。`sim_init` 还读入环境变量 `L1_WAYS`，总容量不变，路数可改。先看上一小节的老例子：L1 改成直接映射，交替访问地址 0 和 32768 的两个冲突块，没有受害者缓存时 200 次访问全部缺失，加 1 项受害者缓存就只剩开头 2 次缺失，其余 198 次都在受害者缓存里命中。

再看 128×128、块大小 16 的分块矩阵乘法，在阻塞缓存上，L1 是直接映射。随着受害者缓存项数增加，L1 缺失率从 4.58% 降到 0.86%，总周期数也逼近同样容量的 4 路组相联缓存，4 项时两者相差已不到 2%。

| L1 的组织 | L1 缺失率 | 总周期数 |
|---|---|---|
| 直接映射，没有受害者缓存 | 4.58% | 20888384 |
| 直接映射，1 项受害者缓存 | 1.70% | 19477766 |
| 直接映射，2 项受害者缓存 | 1.10% | 19185320 |
| 直接映射，4 项受害者缓存 | 0.93% | 19100543 |
| 直接映射，8 项受害者缓存 | 0.86% | 19068137 |
| 4 路组相联，没有受害者缓存 | 0.83% | 18883520 |

这里用阻塞缓存做对比，是因为非阻塞缓存已经把大部分缺失重叠掉了：同一个直接映射 L1 在非阻塞缓存上，没有受害者缓存是 4714598 个周期，有 4 项是 4714580，几乎没有差别。受害者缓存缩短的是缺失造成的等待，缺失已被别的机制藏起来时它的价值就小得多。

## 多体与流水化的缓存

到目前为止缓存每个周期只处理一次访问。超标量处理器每个周期可以发出两三次访存，缓存必须跟得上。最直接的办法是做成多端口存储器，但面积和延迟随端口数迅速增长。常用的折衷是多体（multi-banked）缓存：按块号的低几位把缓存分成几个体，每个体是独立的存储阵列，只有一个端口，不同体的访问可以在同一个周期完成。块号低位相同的两次访问落在同一个体，必须排队，称为体冲突（bank conflict），所以体数通常多于每周期发出的访存数。

另一个办法是流水化（pipelined）缓存。命中要经过读标记、比较、选数据几步，如果由独立的硬件完成，上一次访问进入第二步时，下一次访问就能进入第一步，每个周期开始一次新的访问，而每次命中仍要三个周期。代价是命中延迟变长，遇到缺失、写后读同一块这类冒险时流水线要停顿或转发。

![多体与流水化的缓存。左边是四个体，不同的体可以同一个周期被访问，右边是三级流水，每个周期开始一次新的访问。蓝色是这一步加入的部分。](fig/banks.svg){width=90%}

模拟器没有周期级的端口模型，每次访问独立地算延迟，也不能模拟这一步。

## 多核共享的末级缓存

现代处理器有很多核，每个核有私有的 L1，最后一级缓存（last-level cache，LLC）由所有核共享。好处是容量按需分配，一个核空闲时它的那份可以给别的核用。代价是各核会互相干扰：一个核的访问会替换另一个核的块。

模拟器要为每个核保留一份私有状态，所以把分散的全局变量收进一个结构体：L1、受害者缓存、MSHR，以及这个核自己的时钟。末级缓存只有一个，被所有核共享。访存记录里的核编号决定处理哪个核，`cur` 指向它，每个核还分别统计发往末级缓存的访问中命中和缺失各多少。

```c
typedef struct {                               // 每个核私有的状态：L1 缓存、受害者缓存、MSHR，以及这个核自己的时间
  Cache l1;
  Line l1_lines[512], victim_lines[VICTIM_MAX];
  Mshr mshr[MSHR_MAX];
  uint64_t next_issue, last_done, finish;      // 下一次最早的发出时刻、上一次访存的完成时刻、最后完成的时刻
  uint64_t window[WINDOW_MAX];                 // 最近各次访存的完成时刻，循环使用
  int wpos;
  long accesses, merged, victim_hits;
  long llc_hits, llc_misses;                   // 这个核发往末级缓存的访问中命中和缺失的次数
} Core;
```

```c
void cache_access(const Access *a) {
  cur = &core[a->core];
  cur->accesses++;
  cycle = cur->next_issue;
  if (cycle < cur->window[cur->wpos]) cycle = cur->window[cur->wpos];   // 窗口已满：要等最老的一次访存完成
  if (a->dep && cycle < cur->last_done) cycle = cur->last_done;   // 地址要等上一次访存读出的数据
  int latency = access_level(0, a->addr, a->is_write, 1);   // 全部 MSHR 被占用时，这里会推后 cycle
  uint64_t done = cycle + latency;
  cur->last_done = done;
  cur->window[cur->wpos] = done;
  cur->wpos = (cur->wpos + 1) % nwindow;
  if (done > cur->finish) cur->finish = done;
  cur->next_issue = cycle + gap;
  if (!nmshr && cur->next_issue < done) cur->next_issue = done;   // 阻塞缓存：处理器要等这次访存完成
}
```

`access_level` 改动很小：第 0 级用 `cur->l1`，第 1 级用共享的 `llc`，MSHR 和受害者缓存也取自 `cur`。两个核的访存记录由 `main.c` 先各自生成并记下来，再一个核一次地交替送进模拟器。

```c
// 两个核的访存记录先各自生成，再一个核一次地交替送进模拟器
static void run_shared(void) {
  trace_sink = record;
  trace_core = 0; trace_sweep(0, 160 * 1024, 8);
  trace_core = 1; trace_sweep(0x10000000, 1280 * 1024, 1);
  trace_sink = cache_access;
  for (int i = 0; i < SHARED_LEN; i++) {
    cache_access(&recorded[0][i]);
    cache_access(&recorded[1][i]);
  }
}
```

核 0 反复扫描一块 160 KiB 的区域共 8 遍，它的工作集远大于 32 KiB 的 L1，却小于 256 KiB 的末级缓存，所以第一遍之后应当都在末级缓存里命中。核 1 只扫一遍 1280 KiB，每个块只用一次，没有任何复用。两个核访问不同的地址，不共享数据，只共享缓存。

单独运行时核 0 的末级缓存命中率是 87.5%，除第一遍外全部命中。核 1 同时运行时，每个新块都要进入末级缓存，按最近使用的先后，它们比核 0 的旧块新，于是核 0 的块被一个个换出。核 0 扫完一遍回来再用它们时，这期间插入的块已经超过缓存容量，命中率降到 0。

![多核共享的末级缓存。核 1 的块没有复用，却不断插入，按最近使用的先后把核 0 马上要用的块挤出去。蓝色是核 1 以及它带来的干扰。](fig/shared.svg){width=82%}

| | 核 0 单独运行 | 与核 1 共享 |
|---|---|---|
| 核 0 的末级缓存命中率 | 87.5% | 0% |
| 核 0 的总周期数 | 217608 | 593944 |

核 0 被拖慢了近 2.7 倍，而核 1 自己没有得到任何好处，它的数据本来就不会被再次用到。这是自由竞争的替换策略的问题，它既不区分块是谁的，也不区分块有没有价值。

## 按路划分

办法是不让核 1 去替换核 0 的块，也就是划分（partitioning）末级缓存。按路划分（way partitioning）最常用：把组内的各路分给不同的核，每个核只能替换分给自己的那几路，命中则可以发生在任何一路。我们的末级缓存有 8 路，前 6 路给核 0，后 2 路给核 1。实现只需在选被替换的那一行时，把候选限制在当前核的范围内。

```c
// 当前核在第 lvl 级缓存里允许替换的路的范围 [*lo, *hi)。命中则可以发生在任何一路。
static void way_range(int lvl, const Cache *c, int *lo, int *hi) {
  *lo = 0; *hi = c->ways;
  if (lvl == 1 && llc_split) {
    if (cur == &core[0]) *hi = llc_split;
    else *lo = llc_split;
  }
}
```

```c
  int lo, hi;
  way_range(lvl, c, &lo, &hi);
  Line *victim = &set[lo];
```

```c
    if (w >= lo && w < hi && l->used < victim->used) victim = l;
```

![按路划分。每个核只能替换分给它的那几路，核 0 的 6 路共有 192 KiB，装得下它 160 KiB 的工作集。蓝色是这一步新加入的部分。](fig/partition.svg){width=85%}

划分之后核 0 的命中率恢复到 87.5%，总周期数回到单独运行时的 217608，核 1 的时间一点没变，因为它在 2 路里也一次不命中。划分的大小要合适：核 0 只分到 4 路即 128 KiB，放不下 160 KiB 的工作集，命中率仍然是 0。

最合适的划分取决于各核从多出来的缓存里得到多少好处，Qureshi 和 Patt 提出了依据各核在不同路数下的命中曲线来选择的办法。Intel 的缓存分配技术（Cache Allocation Technology）允许系统软件给不同任务分配不同的路。不需要特殊硬件的办法是页着色（page coloring），由操作系统挑选物理页，使不同任务的页映射到不同的组。按路划分的缺点是路数有限，划得越细，每个核分到的相联度越低。

## 便笺存储

缓存让硬件替程序决定哪些数据留在片上，程序对此一无所知。便笺存储（scratchpad memory，也叫紧耦合存储）相反：它同样是片上的 SRAM，但处在地址空间里一段单独的地址上，程序必须自己用读写指令把数据搬进去，用完再搬回来。硬件不比较标记，也不做替换，访问总是命中，时间固定。

![便笺存储。一段地址对应片上的存储器，处理器直接访问，不经过缓存。程序用读写指令把一个小块搬进来，算完再写回主存。蓝色是这一步新加入的部分。](fig/spm.svg){width=85%}

模拟器里的处理很简单：地址落在 `SPM_BASE` 开始的 32 KiB 里的访问不进缓存，固定花 `SPM_TIME` 个周期。我们取 4 个周期，与 L1 的命中时间相同，使比较公平。

```c
  int latency;
  if (a->addr - SPM_BASE < SPM_SIZE) {         // 便笺存储：地址直接选中存储单元，不查标记，不会缺失
    cur->spm_accesses++;
    latency = SPM_TIME;
  } else {
    latency = access_level(0, a->addr, a->is_write, 1);   // 全部 MSHR 被占用时，这里会推后 cycle
  }
```

要用它，必须自己写搬运的代码。我们改写分块矩阵乘法，在便笺存储里放 A、B、C 三个 16×16 的小块：先把 C 的小块搬进来，对每个 k 方向的小块再搬入 A 和 B 的小块，计算只访问便笺存储，最后把 C 的小块写回主存。搬运用普通的读写完成，读主存经过缓存，写入便笺存储不经过缓存，并且写入不等待刚读出的数据，这是对硬件流水线转发的简化。

```c
// 与 trace_blocked 做同样的计算，但每个小块先被搬进便笺存储，计算只访问便笺存储。
// 便笺存储里依次放 A、B、C 三个小块。搬运用普通的读写完成，写入便笺存储的那一次访存不等待读出的数据。
void trace_blocked_spm(int n, int b) {
  uint32_t A = 0, B = n * n * ELEM, C = 2 * n * n * ELEM;
  uint32_t sA = SPM_BASE, sB = sA + b * b * ELEM, sC = sB + b * b * ELEM;
  for (int ii = 0; ii < n; ii += b)
    for (int jj = 0; jj < n; jj += b) {
      for (int i = 0; i < b; i++)
        for (int j = 0; j < b; j++) {         // 搬入 C 的小块
          emit(LOAD, 0x300, at(C, n, ii + i, jj + j), 0);
          emit(STORE, 0x304, tile(sC, b, i, j), 0);
        }
      for (int kk = 0; kk < n; kk += b) {
        for (int i = 0; i < b; i++)
          for (int j = 0; j < b; j++) {       // 搬入 A 和 B 的小块
            emit(LOAD, 0x308, at(A, n, ii + i, kk + j), 0);
            emit(STORE, 0x30c, tile(sA, b, i, j), 0);
            emit(LOAD, 0x310, at(B, n, kk + i, jj + j), 0);
            emit(STORE, 0x314, tile(sB, b, i, j), 0);
          }
        for (int i = 0; i < b; i++)
          for (int j = 0; j < b; j++) {
            emit(LOAD, 0x318, tile(sC, b, i, j), 0);
            for (int k = 0; k < b; k++) {
              emit(LOAD, 0x31c, tile(sA, b, i, k), 0);
              emit(LOAD, 0x320, tile(sB, b, k, j), 0);
            }
            emit(STORE, 0x324, tile(sC, b, i, j), 0);
          }
      }
      for (int i = 0; i < b; i++)
        for (int j = 0; j < b; j++) {         // 把 C 的小块写回主存
          emit(LOAD, 0x328, tile(sC, b, i, j), 0);
          emit(STORE, 0x32c, at(C, n, ii + i, jj + j), 0);
        }
    }
}
```

下表比较两个版本，缓存版本就是上一小节的分块矩阵乘法。L1 缺失率是缺失次数占全部访存次数的比例，便笺存储版本的全部访存也包括对便笺存储的访问。

| | 128×128 | 256×256 |
|---|---|---|
| 缓存版本的 L1 缺失率 | 0.83% | 16.9% |
| 便笺存储版本的 L1 缺失率 | 0.52% | 0.43% |
| 缓存版本，阻塞缓存的总周期数 | 18883520 | 230403392 |
| 便笺存储版本，阻塞缓存的总周期数 | 21112832 | 179021824 |
| 缓存版本，非阻塞缓存的总周期数 | 4714537 | 37766607 |
| 便笺存储版本，非阻塞缓存的总周期数 | 5454851 | 51784805 |

结论有两面。从缺失看，便笺存储的行为只由程序决定。256×256 时矩阵的行距是 2048 字节，一个小块的各行挤在少数几个组里，缓存版本发生大量冲突缺失，L1 缺失率从 0.83% 升到 16.9%，而便笺存储版本的缺失只来自搬运，与矩阵大小无关，所以在阻塞缓存上它更快。但在非阻塞缓存上，缓存版本的缺失被大量重叠掉了，便笺存储版本还要多做约 13% 的访存来搬运，而且我们写的搬运是单缓冲的，搬运与计算没有重叠，等主存的时间全部暴露出来，反而更慢。真实的系统用 DMA 在计算的同时搬运下一个小块，即双缓冲，才能藏起这部分时间，这超出了本小节的范围。

可见便笺存储不是更快的缓存。它把数据放在哪里的决定权交给软件，换来可预测的时间和没有冲突缺失，也省掉标记存储和比较器，代价是要自己组织搬运。它常见于对时间有严格要求的嵌入式处理器，GPU 的共享内存和许多 AI 加速器的片上缓冲区也是这个思路。

## 预取的三个指标

前面的技术在缺失发生之后减少等待。预取（prefetching）更进一步：在程序用到数据之前就把它取进缓存，让缺失不发生。缓存是被动的，只有访问过的数据才留下副本，第一次访问必然缺失，预取是少数能消除这类强制缺失的办法。代价是要猜对地址，猜错的预取白占带宽，还会把有用的块挤出缓存。

评价预取器看三个指标，先给出定义，后面三种预取器都按它们测量。设没有预取时共有 M 次缺失，其中被预取消除的有 H 次，预取器一共发出 P 次预取，其中后来被需求访问用到的有 U 次。用到一次预取就消除一次缺失，所以 U 与 H 是同一批。

覆盖率（coverage）衡量缺失消除了多少，是被消除的缺失占没有预取时全部缺失的比例，即 H 除以 M。准确率（accuracy）衡量猜得对不对，是被用到的预取占发出的预取的比例，即 U 除以 P，准确率低说明带宽被浪费，缓存里也塞进了无用的块。及时性（timeliness）衡量来得够不够早，是被用到的预取中数据在需求访问到达之前就已到达的比例。预取的块虽然被用到了，需求访问到达时它还没到，处理器仍要等，这样的预取称为迟到（late），只消除了部分缺失代价。

![预取的三个指标。覆盖率看缺失被消除了多少，准确率看发出的预取有多少被用到，及时性看被用到的预取数据是否先于需求访问到达。](fig/metrics.svg){width=92%}

三个指标相互制约。预取得越早越及时，但猜测的地址越远越容易出错，预取得越多覆盖率越高，准确率往往越低。后面的实验会清楚地看到这种制衡。

## 下一行预取

最简单的预取器是下一行预取（next-line prefetching）：访问一个块时顺手把后面的几个块也取进来，它基于空间局部性，顺序扫描时下一个要用的正是下一个块。先要弄清楚什么时候触发。如果只在缺失时触发，块 b 缺失，预取块 b+1，用到 b+1 时它已在缓存里，命中，不再触发，b+2 又要缺失，覆盖率只有一半。更好的办法是第一次用到预取来的块也触发，这样每用一个预取的块就再往前预取一个，预取始终走在需求访问之前，这称为标记预取（tagged prefetch），需要给每一行加一位，表示这一行是预取来的、还没被用过。

模拟器的 `Line` 增加了 `pf` 位。预取来的行把它置 1，需求访问第一次用到时清零并计入被用到的预取数，如果此时数据还没到达（块仍在 MSHR 里），再计入迟到的预取数。缺失或第一次用到预取来的块，都使 `trigger` 为 1。

```c
      if (lvl == 0 && l->pf) {                 // 第一次用到预取来的块
        l->pf = 0;
        cur->pf_useful++;
        trigger = 1;
        if (m) cur->pf_late++;                 // 数据还没到，预取来得太晚
      }
```

`prefetch` 发出一次预取。它先检查块是否已在 L1 里或已在路上，是就放弃。预取也要占一个 MSHR，没有空闲的就放弃，不会让处理器停顿。取块时访问末级缓存，但不算需求访问，取来的块放进 L1 并标上 `pf`。

```c
// 预取 addr 所在的块，放进 L1 并标记为预取来的。块已经在 L1 里、已经在路上、或没有空闲的 MSHR 时放弃。
static void prefetch(uint32_t addr) {
  Cache *c = &cur->l1;
  uint32_t block = addr >> BLOCK_BITS, index = block % c->sets, tag = block / c->sets;
  Line *set = &c->lines[index * c->ways], *victim = &set[0];
  for (int w = 0; w < c->ways; w++) {
    if (set[w].valid && set[w].tag == tag) return;
    if (set[w].used < victim->used) victim = &set[w];
  }
  Mshr *e = free_mshr();
  if (!e || pending(block)) return;
  now++;
  evict(0, *victim, victim->tag * c->sets + index);
  int t = access_level(1, addr, 0, 0);         // 从末级缓存或主存取块，不算作需求访问
  *victim = (Line){ .valid = 1, .pf = 1, .tag = tag, .used = now };
  e->block = block;
  e->done = cycle + t;
  cur->pf_issued++;
}
```

`train` 是预取器本身。每当触发，下一行预取器就预取后面的 `pf_degree` 个块，这个数称为预取度（prefetch degree）。

```c
// 预取器：在触发时机，预取这次访问的块后面的 pf_degree 个块
static void train(const Access *a) {
  uint32_t block = a->addr >> BLOCK_BITS;
  if (pf_kind == 1 && trigger)
    for (int k = 1; k <= pf_degree; k++)
      prefetch((block + k) << BLOCK_BITS);
}
```

三个指标在 `report` 里计算，与上面的定义一一对应。

```c
    long useful = c->pf_useful, issued = c->pf_issued, late = c->pf_late;
    long misses = c->l1.misses;                // 被预取消除的缺失是 useful，仍然发生的缺失是 misses
    double coverage = useful + misses ? (double)useful / (useful + misses) : 0;   // 被消除的缺失占没有预取时全部缺失的比例
    double accuracy = issued ? (double)useful / issued : 0;       // 被用到的预取占发出的预取的比例
    double timeliness = useful ? 1 - (double)late / useful : 0;   // 被用到的预取中数据先于需求访问到达的比例
```

![下一行预取。块 b 缺失时预取后面的 4 个块，第一次用到预取来的块 b+1 时再预取 b+5，让预取始终走在需求访问前面。蓝色是被预取的块。](fig/nextline.svg){width=88%}

预取实验的参数从环境变量读入，`PF` 选择预取器，`DEGREE` 是预取度。仍用 256×256 的矩阵按行遍历，共 8192 个块。下表是不同预取度下的结果。顺序访问最容易猜，覆盖率和准确率从一开始就接近 100%。可是预取度小时及时性是 0：每个块的 8 次访存只相隔 8 个周期，而取一个块要 116 个周期，预取得太近，数据总在需求访问之后才到。预取度到 16 时，预取走在需求访问之前足够远，及时性升到 99.94%，总周期数降到 65623，接近处理器每个周期发出一次访存的下限 65536。

| 预取度 | 覆盖率 | 准确率 | 及时性 | 总周期数 |
|---|---|---|---|---|
| 不预取 | 0% | 无 | 无 | 237592 |
| 1 | 99.99% | 99.99% | 0% | 183580 |
| 2 | 99.99% | 99.98% | 0% | 153004 |
| 4 | 99.99% | 99.95% | 0.05% | 114748 |
| 8 | 99.99% | 99.90% | 0.10% | 76556 |
| 16 | 99.99% | 99.81% | 99.94% | 65623 |

所需的预取度可以估算，它至少要等于缺失延迟除以处理器消耗一个块的时间，这里是 116 除以 8，约 15 个块。预取度并非越大越好，太大时预取的块会在被用到之前就被挤出缓存。

下一行预取的局限也很清楚。程序每隔一个块访问一次，也就是步长 128 字节时，预取度为 1 的预取一个也用不到，准确率为 0，预取度为 2 时准确率约一半。对列优先遍历这类步长很大的访问，下一行预取完全没用，覆盖率不到 0.01%。

## 以 PC 索引的步长预取

规则的访问往往有固定的步长（stride），比如矩阵按列访问，每次相隔一整行。步长预取器观察地址序列，发现相邻两次访问的地址差总是同一个值，就用它往前推。但程序里常常交错着多条访存指令：朴素矩阵乘法的内层循环依次读 A 的一个元素、读 B 的一个元素，把这些访问混在一起看，地址差跳来跳去，什么规律也看不出。办法是把不同指令的访问分开，以 PC 为索引，每条访存指令一个表项，记录这条指令上次访问的地址和最近看到的步长，这就是前面给访存记录加上 PC 的原因。真实的处理器里 PC 随指令一起流动，预取器可以得到它。

表项里还有一位，表示这个步长是否已经重复出现。一条指令第一次出现只是登记，第二次算出一个步长，但可能只是巧合，第三次步长与上一次相同，才认为步长已确认，开始预取：从当前地址出发，每隔一个步长预取一个地址，共 `pf_degree` 个，步长为 0 不预取。

```c
// 步长预取器的一个表项：某条指令上次访问的地址，最近一次看到的步长，以及这个步长是否已经重复出现
typedef struct { int valid, confirmed; uint32_t pc, last; int32_t stride; } StrideEntry;
```

```c
// 预取器。下一行预取器在触发时机预取这次访问的块后面的 pf_degree 个块。
// 步长预取器在每次访问时用指令地址查表：同一条指令连续两次的地址之差相同，就按这个步长预取后面的 pf_degree 个地址。
static void train(const Access *a) {
  uint32_t block = a->addr >> BLOCK_BITS;
  if (pf_kind == 1 && trigger)
    for (int k = 1; k <= pf_degree; k++)
      prefetch((block + k) << BLOCK_BITS);
  if (pf_kind == 2) {
    StrideEntry *t = &cur->stride_table[(a->pc >> 2) % 16];
    if (!t->valid || t->pc != a->pc) {         // 这条指令还不在表里：登记它，下次再算步长
      *t = (StrideEntry){ .valid = 1, .pc = a->pc, .last = a->addr };
      return;
    }
    int32_t stride = (int32_t)(a->addr - t->last);
    t->confirmed = stride == t->stride;
    t->stride = stride;
    t->last = a->addr;
    if (t->confirmed && stride != 0)
      for (int k = 1; k <= pf_degree; k++)
        prefetch(a->addr + (uint32_t)(k * stride));
  }
}
```

步长预取器看的是每一次访问，而不只是缺失，因为要看到完整的地址序列才能算出步长。它发出的预取同样经过 `prefetch` 放进 L1，三个指标的算法不变。

![以 PC 为索引的步长预取器。每条访存指令一个表项，同一条指令连续两次的地址之差重复出现，就按这个步长往前预取。蓝色是这一步新加入的部分。](fig/stride.svg){width=92%}

为了弄清预取器能否认出访存模式，下面的实验把窗口缩小到 8，使 MSHR 不被需求访问占满，预取不会因为没有空闲的 MSHR 而被放弃，预取度取 8。五种访存模式是：每隔 128 字节读一次；256×256 的矩阵按列遍历，步长 2048 字节；128×128 的朴素矩阵乘法，A 的步长是 8 字节，B 的步长是 1024 字节，两条指令交错；三个数组同时顺序访问的向量加法；随机的指针追逐。

| 访存模式 | 下一行：覆盖率 | 下一行：准确率 | 步长：覆盖率 | 步长：准确率 |
|---|---|---|---|---|
| 每隔 128 字节读一次 | 87.5% | 46.7% | 100% | 100% |
| 256×256 按列遍历 | 0% | 0% | 96.5% | 96.9% |
| 128×128 朴素矩阵乘法 | 2.8% | 1.0% | 96.9% | 94.0% |
| 三个数组的向量加法 | 100% | 99.6% | 100% | 100% |
| 随机的指针追逐 | 0.7% | 0.1% | 0% | 没有预取 |

步长预取器对前三种模式的覆盖率与准确率都很高，下一行预取几乎无能为力。朴素矩阵乘法里 B 每次跨 16 个块，下一行预取每缺失一次就白白预取 8 个块，准确率只有 1.0%，还占满了 MSHR 和缓存。步长预取器分别认出 A 的 8 字节步长和 B 的 1024 字节步长，覆盖率达到 96.9%。随机的指针追逐没有稳定的步长，步长预取器一次预取也不发。

还有一点值得注意，步长预取器的预取度以步长为单位。向量加法里每条指令的步长是 8 字节，预取度 8 只相当于往前 64 字节，不到一个块，所以及时性是 0，而下一行预取的预取度以块为单位，及时性是 100%。步长小于块时，预取距离应按块来算。

## 流预取

下一行预取直接把预取的块放进缓存，预取错了，这些块占着 L1 的行，还会挤掉有用的块，称为缓存污染（cache pollution）。流预取（stream prefetching）用另一种办法避免污染：给预取的块一个单独的小缓冲，称为流缓冲（stream buffer，Jouppi 在 1990 年与受害者缓存一起提出）。它是一个先进先出的队列，依次存放顺序的几个块，只有队列头部的块被真正需要时才取走放进 L1。

流缓冲只在确认是顺序的访问流之后才分配。我们记下最近几次缺失的块号，如果块 b 缺失而最近缺失过块 b−1，就认为遇到了顺序的流，分配一个流缓冲，预取从 b+1 开始的 `pf_degree` 个块。以后 L1 缺失时，如果缺失的块恰在某个流缓冲的头部，就从这里取走，队列前移一块并在尾部补取下一块。孤立的缺失不触发预取，所以随机访问几乎不产生没用的预取。

```c
// 流缓冲：依次存放块 head、head+1、…，ready 记录各块到达的时刻。它自带存储，不占用 L1 的行和 MSHR。
enum { STREAMS = 4, DEPTH_MAX = 16, RECENT = 8 };
typedef struct { int valid; uint32_t head; uint64_t ready[DEPTH_MAX], used; } Stream;
```

```c
// 缺失的块是否在某个流缓冲的头部
static Stream *stream_head(uint32_t block) {
  for (int i = 0; i < STREAMS; i++)
    if (cur->streams[i].valid && cur->streams[i].head == block) return &cur->streams[i];
  return NULL;
}
```

```c
// 把流缓冲头部的块取走：流缓冲前移一块，并在末尾补取新的一块。返回这次访问的延迟。
static int stream_take(Stream *s) {
  int wait = s->ready[0] > cycle ? (int)(s->ready[0] - cycle) : 0;   // 数据还没到就要等
  cur->pf_useful++;
  if (wait) cur->pf_late++;
  for (int i = 0; i + 1 < pf_degree; i++)
    s->ready[i] = s->ready[i + 1];
  s->ready[pf_degree - 1] = fetch_block(s->head + pf_degree);
  s->head++;
  s->used = now;
  return cur->l1.hit_time + 1 + wait;
}
```

```c
  Stream *s = lvl == 0 && pf_kind == 3 ? stream_head(block) : NULL;   // 缺失的块在流缓冲的头部吗
  if (demand && !s) { c->misses++; if (lvl == 1) cur->llc_misses++; }
  if (lvl == 0 && !s) trigger = 1;
  Mshr *e = lvl == 0 && nmshr ? allocate() : NULL;
  evict(lvl, *victim, victim->tag * c->sets + index);   // 脏块写入下一级；写缓冲吸收这部分时间
  int t = s ? stream_take(s) : c->hit_time + access_level(lvl + 1, addr, 0, demand);   // 缺失时到流缓冲或下一级取块
```

```c
  if (pf_kind == 3 && trigger) {
    int sequential = 0;
    for (int i = 0; i < RECENT && i < cur->nrecent; i++)
      if (cur->recent[i] == block - 1) sequential = 1;
    cur->recent[cur->nrecent++ % RECENT] = block;
    if (sequential) {
      Stream *s = &cur->streams[0];
      for (int i = 1; i < STREAMS; i++)
        if (cur->streams[i].used < s->used) s = &cur->streams[i];   // 换掉最久未用的流
      s->valid = 1;
      s->head = block + 1;
      s->used = now;
      for (int i = 0; i < pf_degree; i++)
        s->ready[i] = fetch_block(block + 1 + i);
    }
  }
```

第一段是流缓冲的数据结构，它自带存储，不占 L1 的行和 MSHR。第二、三段在缓冲头部查找和取走。第四段在 L1 缺失的路径上：缺失的块在流缓冲头部时从那里取块，不访问下一级，这样的缺失被预取消除了，所以不计为 L1 缺失。第五段在 `train` 里，根据最近缺失的块号决定是否分配新的流缓冲。

![流预取。连续两次缺失的块相邻，就分配一个流缓冲，预取后面的几个块。缺失的块恰在流缓冲头部时从这里取走，并在尾部补取一块。蓝色是这一步新加入的部分。](fig/stream.svg){width=92%}

三种预取器放在一起比较，仍取预取度 8、窗口 8。

| 访存模式 | 下一行：覆盖率与准确率 | 步长：覆盖率与准确率 | 流：覆盖率与准确率 |
|---|---|---|---|
| 每隔 128 字节读一次 | 87.5%，46.7% | 100%，100% | 0%，没有预取 |
| 256×256 按列遍历 | 0%，0% | 96.5%，96.9% | 0%，没有预取 |
| 128×128 朴素矩阵乘法 | 2.8%，1.0% | 96.9%，94.0% | 0%，没有预取 |
| 三个数组的向量加法 | 100%，99.6% | 100%，100% | 99.9%，99.6% |
| 随机的指针追逐 | 0.7%，0.1% | 0%，没有预取 | 0%，没有预取 |

流预取只擅长步长为一个块的顺序访问，三个数组同时顺序访问时它同时用了三个流缓冲，覆盖率和准确率都在 99% 以上，其他模式一概不理，包括每隔一个块访问这种缺失的块不相邻的情形，不会分配流缓冲。随机的指针追逐里，下一行预取一共发出 317092 次预取，几乎都没用，流预取只发出 48 次。每多一次没用的预取，就多占一份存储器带宽和一个 MSHR，还可能挤掉有用的块。

三种预取器分别擅长顺序访问、固定步长的访问和需要避免污染的顺序流，真实的处理器往往几种并存，各管一类访问模式。

## 预取的控制

预取的激进程度，也就是预取度的大小，同时影响全部三个指标以及对带宽和缓存的占用。上面的实验已经看到，最合适的预取度随访存模式而变：顺序访问需要大的预取度才及时，而对于每隔一个块的访问，下一行预取的预取度一大，准确率就降到一半以下。固定的配置一定会在某些程序上吃亏。

反馈式预取（feedback directed prefetching，Srinath 等人在 2007 年提出）让硬件自己调节。它用计数器统计一段时间内发出的预取数、被用到的预取数和迟到的预取数，这正是我们在 `report` 里算的量。每隔一段固定的时间，控制器把统计出的准确率与阈值比较，决定怎样调整预取度。准确率高而迟到的预取多，说明预取是对的但来得太晚，就加大预取度。准确率低，说明大量预取被浪费，就减小预取度，必要时关闭预取。准确率低时还可以让预取来的块插入缓存中容易被替换的位置，减少污染。这样每个程序、每个阶段都能找到合适的激进程度，同时得到更高的性能和更低的带宽消耗。

![预取的控制。计数器统计预取的发出数、用到数和迟到数，控制器每隔一段时间用准确率等指标调整预取度。右侧是一组调整规则的例子。](fig/control.svg){width=90%}

预取还有许多方向本小节没有展开，例如记住某个地址之后常出现哪些地址的相关性预取，它能处理链表这样的不规则访问，以及用强化学习选择预取偏移的学习型预取器。软件也可以插入预取指令，对规则的数组访问很有效。它们评价的指标仍是覆盖率、准确率和及时性，再加上对带宽和缓存污染的影响。

## 参考来源

- ETH Zürich《Computer Architecture》：Memory Hierarchy and Caches、Cache Design and Management、Prefetching 系列各讲，以及多核缓存管理与内存干扰的讲义。
- Carnegie Mellon University 15-418《Parallel Computer Architecture and Programming》：Prefetching 与 Memory 各讲。
- UC Berkeley CS61C《Great Ideas in Computer Architecture》：缓存优化与预取的相关讲义。
- John L. Hennessy 和 David A. Patterson，《Computer Architecture: A Quantitative Approach》：附录 B “Review of Memory Hierarchy”与第 2 章 “Memory Hierarchy Design”，其中有非阻塞缓存、关键字优先、多体缓存与预取的讨论。
- David Kroft，“Lockup-Free Instruction Fetch/Prefetch Cache Organization”，ISCA 1981，非阻塞缓存与 MSHR 的最早描述。
- Norman P. Jouppi，“Improving Direct-Mapped Cache Performance by the Addition of a Small Fully-Associative Cache and Prefetch Buffers”，ISCA 1990，受害者缓存与流缓冲。
- Alan Jay Smith，“Sequential Program Prefetching in Memory Hierarchies”，IEEE Computer，1978，下一行预取与标记预取。
- Jean-Loup Baer 和 Tien-Fu Chen，“An Effective On-Chip Preloading Scheme to Reduce Data Access Penalty”，Supercomputing 1991，以指令地址为索引的步长预取。
- Subbarao Palacharla 和 Richard E. Kessler，“Evaluating Stream Buffers as a Secondary Cache Replacement”，ISCA 1994。
- Santhosh Srinath、Onur Mutlu、Hyesoon Kim 和 Yale N. Patt，“Feedback Directed Prefetching: Improving the Performance and Bandwidth-Efficiency of Hardware Prefetchers”，HPCA 2007。
- Moinuddin K. Qureshi 和 Yale N. Patt，“Utility-Based Cache Partitioning: A Low-Overhead, High-Performance, Runtime Mechanism to Partition Shared Caches”，MICRO 2006。
- Rajeshwari Banakar 等，“Scratchpad Memory: A Design Alternative for Cache On-chip Memory in Embedded Systems”，CODES 2002。
- Intel 64 and IA-32 Architectures Software Developer’s Manual，Cache Allocation Technology 一章。

本小节的图均为本书自绘，源文件在 `fig/` 目录，代码在 `code/` 目录。
