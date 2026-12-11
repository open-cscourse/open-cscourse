# 存储层次与缓存基础

处理器每个周期都能发出访存请求，而一次主存访问要等上百个周期。如果每次请求都老老实实地去主存，处理器大部分时间会闲着。缓存是硬件给出的回答：在处理器和主存之间放一小块又快又贵的存储器，把最近用过的数据留在里面。本小节从没有缓存的基线出发，用 C 语言写一个缓存模拟器，依次加入直接映射、组相联、LRU 替换、写回与写分配、缺失分类和第二级缓存，每一步只加一样东西，并说明为什么需要它。然后用 C 程序生成行优先与列优先遍历、朴素与分块矩阵乘法的访存记录，喂给模拟器，看缓存怎样让同样的计算快上十几倍。最后写一个小程序在真实的机器上测量访问延迟，从曲线里读出这台机器各级缓存的大小。

这里的模拟器不改动 3.2 节的处理器，只关心处理器发出的访存地址。缓存对程序的运行结果不可见，它只影响时间，所以只看地址和时间就够了。预取、非阻塞缓存等降低缺失代价的技术见下一小节，缓存一致性见 3.3.3，虚拟地址的翻译见 3.3.4。

## 处理器要等内存

主存用 DRAM（dynamic random access memory）做成，每个存储单元只有一个晶体管和一个电容，密度高、成本低，但容量大，读出要经过译码、字线、位线和灵敏放大器，所以慢。缓存用 SRAM（static random access memory），每个单元有六个晶体管，读得快，但占面积大、成本高，容量只能做得很小。没有一种器件能同时又大、又快、又便宜，计算机只能把它们叠起来用。

![存储层次。越靠近处理器的层越小、越快、越贵，每一层都是下一层的缓存。](fig/hier.svg){width=82%}

图中每一层保存下一层中一部分数据的副本，处理器先问最上面的一层，没有再问下面一层。所以对任意一层来说，它的上一层就是它的缓存，这个机制从寄存器到磁盘反复出现，只是管理它的是编译器、硬件还是操作系统各不相同。本小节只讨论由硬件自动管理的那几层，也就是处理器和主存之间的缓存。图中蓝色的延迟是我们在一台真实的机器上测得的，本小节的最后一节会说明怎样测。

这个办法能奏效，是因为程序的访存不是随机的。

## 局部性

程序在一小段时间里反复访问的地址往往集中在很小的范围内，这个现象叫局部性（locality），分成两种。刚访问过的地址很可能很快再次被访问，称为时间局部性（temporal locality）。刚访问过的地址附近的地址很可能很快被访问，称为空间局部性（spatial locality）。循环里的变量体现时间局部性，顺序扫描数组体现空间局部性。缓存对这两种局部性各有一个对应的做法：把用过的数据留下来，利用时间局部性；每次不只搬一个字，而是把相邻的一整个块（block，本小节取 64 字节）一起搬进来，利用空间局部性。

要研究缓存，需要一个描述程序访问了哪些地址的对象，它叫访存记录（memory trace）：按时间顺序排列的一串访问，每一项是一次读或写，加上被访问的字节地址。缓存模拟器只需要这个记录，不需要程序真正算出什么。模拟器通过下面的接口接收访存记录，`cache_access` 每被调用一次就代表处理器发出一次访存，`report` 在记录结束时打印统计结果。

```c
// 访存记录的生产者和缓存模拟器之间的接口。
#include <stdint.h>

void cache_access(int is_write, uint32_t addr);   // 由各阶段的模拟器实现：处理一次访存
void report(void);                                // 由各阶段的模拟器实现：打印统计结果
```

访存记录由我们用 C 程序生成。先看最简单的例子，遍历一个 n×n 的 `double` 矩阵。C 语言按行优先（row-major）存放二维数组，第 i 行第 j 列的元素与矩阵首地址的距离是 (i×n+j)×8 字节，其中 8 是一个 `double` 的大小。按行遍历时，内层循环让 j 变化，相邻两次访问的地址只差 8 字节。按列遍历时，内层循环让 i 变化，相邻两次访问相差 8n 字节，也就是整整一行。

```c
// 第 i 行第 j 列的元素在以 base 为起点的 n×n 矩阵里的字节地址（行优先存放）
static uint32_t at(uint32_t base, int n, int i, int j) {
  return base + (uint32_t)(i * n + j) * ELEM;
}

void trace_rows(int n) {
  for (int i = 0; i < n; i++)
    for (int j = 0; j < n; j++)
      cache_access(LOAD, at(0, n, i, j));
}

void trace_cols(int n) {
  for (int j = 0; j < n; j++)
    for (int i = 0; i < n; i++)
      cache_access(LOAD, at(0, n, i, j));
}
```

![对 8×8 的 double 矩阵遍历时访存地址随次序的变化。8×8 个 double 共 512 字节，恰好是 8 个块，每一行是一个块。](fig/locality.svg){width=88%}

左边的行优先遍历连续 8 次访问同一个块，然后进入下一个块；右边的列优先遍历每一次都换一个块；矩阵一大，等回到第一个块时，它里面的数据多半已经被挤出了缓存。两种遍历做的计算一模一样，访存的局部性却大不相同。

## 第 0 步　每次访存都付出主存延迟

最简单的模拟器没有缓存，每一次访存都要访问主存。我们用周期数度量时间，约定一次主存访问需要 100 个周期。本小节最后一节在一台真实的机器上测得的主存延迟约为 107 纳秒，折合两百多个周期，这里取 100 只是为了让数字整齐，我们关心的是各种设计之间的比较。

```c
void cache_access(int is_write, uint32_t addr) {
  (void)is_write; (void)addr;      // 没有缓存，读写和地址都不影响时间
  accesses++;
  cycles += MEM_TIME;
}
```

小节目录下的 `main.c` 是测试驱动，它按命令行参数调用 `trace.c` 里的生成函数，或者从标准输入读入一份文本形式的访存记录，最后调用 `report`。例如 `./c0 matmul 128` 对 128×128 的矩阵乘法生成访存记录，一共访存 4210688 次，每次都等主存，总共花去 421068800 个周期。这就是后面所有改进要比较的基线，平均每次访存 100 个周期。

![第 0 步没有缓存，每次访存都要等待主存。蓝色是这一步新加入的部分。](fig/baseline.svg){width=50%}

## 第 1 步　直接映射缓存

缓存里存放的是主存中若干个块的副本。处理器给出一个地址后，缓存要回答两个问题，这个地址所在的块在不在缓存里，在的话放在哪里。回答的办法是规定每个块只能放在缓存里某一个固定的位置，这样查找时只需要看那一个位置。这种做法叫直接映射（direct-mapped）。

具体地说，把缓存分成若干个行（line），每行放一个块。设块大小是 64 字节，缓存有 512 行，总容量就是 64×512＝32 KiB。把 32 位地址分成三段。最低的 6 位在块内选择一个字节，叫块内偏移（offset）。再往上的 9 位决定这个块放在哪一行，叫索引（index），因为一共有 512 行，恰好需要 9 位。剩下的 17 位叫标记（tag）。多个块可以拥有相同的索引，标记用来区分当前放在这一行里的是其中哪一个块。每一行除了数据，还要保存标记和一个有效位（valid bit），有效位表示这一行里是不是真的存放了数据，因为开机时缓存是空的。

![一个 32 位地址划分成标记、索引和块内偏移。以地址 0x00012A4C 为例，它的块内偏移是 12，索引是 169，标记是 2。](fig/addr.svg){width=88%}

选择中间的位而不是高位做索引有一个理由。地址连续的块，索引也是连续的，所以顺序访问的一段数据会均匀地落在不同的行上，不会互相挤占；如果拿高位做索引，一大段连续的数据都会挤进同一行。

代码里，地址的三段用移位和掩码取出。`BLOCK_BITS` 和 `INDEX_BITS` 是块内偏移和索引的位数，`SETS` 是行数。块内偏移在这个模拟器里用不到，因为我们只记录块在不在，不保存块里的数据：命中与否和花多少时间都与数据的值无关。

```c
void cache_access(int is_write, uint32_t addr) {
  (void)is_write;                              // 暂时不区分读和写
  uint32_t index = (addr >> BLOCK_BITS) & (SETS - 1);
  uint32_t tag = addr >> (BLOCK_BITS + INDEX_BITS);
  Line *l = &lines[index];
  if (l->valid && l->tag == tag) {
    hits++;
    cycles += HIT_TIME;
  } else {
    misses++;
    l->valid = 1;                              // 从主存取回整个块，替换原来的块
    l->tag = tag;
    cycles += HIT_TIME + MEM_TIME;
  }
}
```

查找时，用索引找到那一行，再比较行里的标记和地址的标记。有效位为 1 且标记相同就是命中（hit），花费 `HIT_TIME` 个周期。否则是缺失（miss），要从主存取回整个块，用它替换这一行原有的内容，花费访问缓存加上访问主存的时间。

![直接映射缓存的结构。索引选出一行，行里的标记与地址的标记比较，结果再与有效位相与得到命中信号，块内偏移从数据块里选出所需的字节。蓝色是这一步新加入的部分。](fig/direct.svg){width=70%}

测试一下。对 256×256 的矩阵按行遍历，命中率正好是 7/8＝87.5%，因为每个块有 8 个 `double`，第一次访问缺失，之后 7 次访问命中。平均每次访存 16.5 个周期，是基线的六分之一。按列遍历同样的矩阵，每次访问相隔 2048 字节，下一次访问的块和上一次不同，一次都没有命中，平均每次 104 个周期，比没有缓存还慢一点，因为缺失时多付了一次查缓存的时间。

直接映射的另一个缺点是，两个块如果索引相同，就会互相把对方挤走。地址 0 和 32768 的两个块相差正好一个缓存的大小，索引相同。如果程序交替访问它们，每一次访问都会把对方换出去，200 次访问一次也不命中，尽管缓存的其余 511 行全是空的。

## 第 2 步　组相联

直接映射的问题在于每个块只有一个位置可去。组相联（set-associative）缓存放宽这一点：把相邻的几行合成一个组（set），索引选出的是组，块可以放在组内任意一路（way）。查找时要同时比较组内每一路的标记，任何一路匹配就命中。每组有 w 路的缓存称为 w 路组相联，直接映射就是 w 等于 1 的特例。我们保持总容量 32 KiB 不变，改成每组 4 路、128 组，索引因此缩短为 7 位，标记变成 19 位。

```c
void cache_access(int is_write, uint32_t addr) {
  (void)is_write;
  uint32_t index = (addr >> BLOCK_BITS) & (SETS - 1);
  uint32_t tag = addr >> (BLOCK_BITS + INDEX_BITS);
  for (int w = 0; w < WAYS; w++) {             // 硬件里这 4 次比较是同时进行的
    Line *l = &lines[index][w];
    if (l->valid && l->tag == tag) {
      hits++;
      cycles += HIT_TIME;
      return;
    }
  }
  misses++;
  Line *l = &lines[index][next_way[index]];
  next_way[index] = (next_way[index] + 1) % WAYS;
  l->valid = 1;
  l->tag = tag;
  cycles += HIT_TIME + MEM_TIME;
}
```

缺失时需要在组内选一路来替换。这里先用最简单的办法，每组维护一个指针，按顺序轮流替换各路，这等价于先进先出（FIFO）。代码里的循环是串行的，硬件里则是 4 个比较器同时工作，这正是组相联需要更多电路、命中时间稍长的原因。

![4 路组相联缓存。索引选出一组，组内 4 路的标记同时与地址的标记比较。蓝色的第 1 到 3 路和比较器是这一步新加入的部分。](fig/assoc.svg){width=80%}

同样交替访问地址 0 和 32768，现在只有开头的 2 次缺失，其余 198 次全部命中，两个块各占组里的一路。路数越多，冲突越少，但比较器越多，命中时间也越长，所以实际的一级缓存通常只有 4 到 8 路。不过对列优先遍历 256×256 的矩阵，4 路仍然救不了。相邻两行相隔 2048 字节，也就是 32 个块，索引每次前进 32，128 个组里只有 4 个组会被用到，这 4 个组共 16 路，容纳不了一列的 256 个块。步长是 2 的幂的访问模式常常造成这种集中到少数几个组的冲突。

## 第 3 步　LRU 替换

组满了以后，换掉哪一路？轮流替换不考虑哪些块最近用过，可能把正被反复使用的块换走。根据时间局部性，最久没有被使用的块（least recently used，LRU）最不可能很快再被用到，所以换掉它。实现方法是给每一路记一个最近使用时刻：每次访问一个块，把它的时刻更新为当前时刻；缺失时选时刻最小的一路替换。空行的时刻是 0，所以会先被选中，不需要单独处理。

```c
  now++;
  Line *victim = &lines[index][0];
  for (int w = 0; w < WAYS; w++) {
    Line *l = &lines[index][w];
    if (l->valid && l->tag == tag) {
      hits++;
      l->used = now;                           // 命中时更新最近使用时刻
      cycles += HIT_TIME;
      return;
    }
    if (l->used < victim->used) victim = l;    // 空行的 used 为 0，所以总是先被选中
  }
  misses++;
  victim->valid = 1;
  victim->tag = tag;
  victim->used = now;
  cycles += HIT_TIME + MEM_TIME;
}
```

![LRU 替换。每一路记录最近一次使用的时刻，缺失时替换时刻最小的一路。蓝色是这一步新加入的部分。](fig/lru.svg){width=62%}

构造一个对比的例子。让 5 个映射到同一组的块 X0 到 X4 按 X0、X1、X0、X2、X0、X3、X0、X4 的顺序循环访问，其中 X0 是热点，而组里只有 4 路。轮流替换时，X0 每隔几轮就会被换走，800 次访问命中 300 次。LRU 下 X0 总是刚被用过，从不被替换，800 次访问命中 399 次，其中除第一次以外，每次访问 X0 都命中。LRU 并不总是更好，如果循环地依次访问比路数多一个的块，它每次都会换掉下一个即将被用到的块，命中率是 0。硬件实现精确的 LRU 在路数多时需要的存储和比较都很可观，所以多数处理器使用近似的方法，例如用一棵二叉树上的几个比特近似记录最近使用的顺序，这叫树形伪 LRU。

## 第 4 步　写回与写分配

到现在为止，模拟器把写和读一样处理，只检查地址，这忽略了一个事实：写入的数据最终必须回到主存。写操作时缓存怎么办，有两组选择。

写命中时，一种办法是同时更新缓存和主存，叫写穿（write-through），每次写都要等主存，所以慢。另一种办法是只更新缓存里的副本，并在这一行上记一个脏位（dirty bit），表示它比主存里的更新，等这一行被替换时才把它写回主存，叫写回（write-back）。程序往往连续多次写同一个块，写回把这些写合并成一次主存访问。

写缺失时，一种办法是把块先取进缓存再修改，叫写分配（write-allocate）。另一种是不取进缓存，直接写主存，叫不写分配（no-write-allocate）。写回缓存通常配合写分配，因为后续对同一块的读写还有机会命中。

```c
void cache_access(int is_write, uint32_t addr) {
  uint32_t index = (addr >> BLOCK_BITS) & (SETS - 1);
  uint32_t tag = addr >> (BLOCK_BITS + INDEX_BITS);
  now++;
  Line *victim = &lines[index][0];
  for (int w = 0; w < WAYS; w++) {
    Line *l = &lines[index][w];
    if (l->valid && l->tag == tag) {
      hits++;
      l->used = now;
      if (is_write) l->dirty = 1;              // 写命中：只改缓存里的副本
      cycles += HIT_TIME;
      return;
    }
    if (l->used < victim->used) victim = l;
  }
  misses++;
  if (victim->valid && victim->dirty) {        // 被替换的块是脏的，先写回主存
    writebacks++;
    cycles += MEM_TIME;
  }
  victim->valid = 1;                           // 写分配：写缺失也先把块取进缓存
  victim->dirty = is_write;
  victim->tag = tag;
  victim->used = now;
  cycles += HIT_TIME + MEM_TIME;
}
```

代码里每一行多了一个 `dirty` 字段。写命中时把它置 1。缺失时先看被替换的那一行是否有效且脏，如果是，就多付一次主存访问把它写回。新取进来的块如果是因为写而取的，它一进来就是脏的。

![写回与写分配。编号 1 是写命中，只修改缓存里的块并把脏位 D 置 1，不访问主存。编号 2 是写缺失，先把整个块从主存取进缓存，再修改它。编号 3 是替换一个脏位为 1 的块，先把整块写回主存，脏位为 0 的块直接丢弃。蓝色是这一步新加入的脏位和三种数据流动。](fig/writeback.svg){width=88%}

用一个例子看效果：对 64 KiB 连续地址各写一次 8 字节，共 8192 次写，涉及 1024 个块。缓存只有 512 个块，所以前 512 个块在后半段会被换出。结果是命中 7168 次，也就是每个块第一次写缺失，其余 7 次命中，写回 512 次。如果用写穿，8192 次写都要去主存，是写回的 16 倍。

## 第 5 步　缺失的三种原因

改进缓存之前要知道缺失从哪里来。缺失可以分成三类，因为它们的治疗办法不同。

第一类是强制缺失（compulsory miss），也叫冷缺失，指块从来没有被访问过，第一次访问必然缺失，再大的缓存也避免不了。第二类是容量缺失（capacity miss），指程序用到的块太多，同时放不下，即使缓存是全相联的、可以把块放在任意位置，也会缺失。剩下的是冲突缺失（conflict miss），指容量其实够，但映射方式让太多块挤到同一组，被迫互相替换。

分类的办法是在模拟器里再放一个对照，一个容量与它相同、全相联、LRU 替换的缓存，每次访问时同样更新它。真实的缓存缺失时，如果这个块从来没见过，就是强制缺失。见过，而对照缓存命中，说明容量够，缺失是映射造成的，是冲突缺失。对照缓存也缺失，就是容量缺失。

```c
// 在对照用的全相联缓存里访问一次，返回是否命中
static int fully_associative(uint32_t block) {
  int victim = 0;
  for (int i = 0; i < CAPACITY; i++) {
    if (fa_used[i] && fa_block[i] == block) {
      fa_used[i] = now;
      return 1;
    }
    if (fa_used[i] < fa_used[victim]) victim = i;
  }
  fa_block[victim] = block;
  fa_used[victim] = now;
  return 0;
}
```

```c
  misses++;
  if (!seen[block]) compulsory++;              // 这个块从未出现过
  else if (fa_hit) conflict++;                 // 同样容量的全相联缓存能命中，是映射方式造成的
  else capacity++;                             // 全相联缓存也放不下
  seen[block] = 1;
```

第一段是对照用的全相联缓存，用线性查找实现，只用于分析，不模仿硬件。第二段在缺失时归类，`seen` 数组记录每个块有没有出现过。

![缺失分类的判定顺序。蓝色是这一步新加入的部分。](fig/classify.svg){width=62%}

下表是 4 路缓存上几个访存序列的缺失分类。

| 访问序列 | 访存次数 | 强制缺失 | 容量缺失 | 冲突缺失 |
|---|---|---|---|---|
| 256×256 按行遍历 | 65536 | 8192 | 0 | 0 |
| 256×256 按列遍历 | 65536 | 8192 | 0 | 57344 |
| 1024×1024 按列遍历 | 1048576 | 131072 | 917504 | 0 |
| 128×128 朴素矩阵乘法 | 4210688 | 6144 | 260096 | 1866896 |
| 128×128 分块矩阵乘法，块大小 16 | 4456448 | 6144 | 17920 | 12880 |

按行遍历只有强制缺失。256×256 按列遍历时，一列的 256 个块只占 16 KiB，全相联缓存放得下，所以缺失几乎都是冲突缺失，这与前一步的分析相同，步长 2048 字节让这些块挤在少数几个组里。换成 1024×1024，一列有 1024 个块，比整个缓存的 512 个块还多，全相联也放不下，缺失成了容量缺失。朴素矩阵乘法的缺失主要是冲突缺失，分块把缺失总数减少到约六十分之一，后面再看它为什么有效。

## 第 6 步　两级缓存与平均访存时间

缓存越大命中率越高，但越大也越慢。一级缓存必须很快，所以很小，缺失之后再放一个大一些、慢一些的二级缓存，接住大部分从一级缓存漏下来的访问，只有二级也缺失才去主存。设一级缓存命中时间为 t₁、缺失率为 m₁，二级缓存命中时间为 t₂、缺失率为 m₂，主存访问时间为 t₃，则平均访存时间（average memory access time，AMAT）为

$$\text{AMAT} = t_1 + m_1\,(t_2 + m_2\, t_3)$$

这里的 m₂ 是局部缺失率（local miss rate），也就是到达二级缓存的那些访问中，在二级缓存缺失的比例。二级缓存只看得到一级缓存没接住的访问，所以它的局部缺失率常常很高。要和一级缓存比较，应当用全局缺失率（global miss rate），也就是占全部访存的比例 m₁m₂。

![两级缓存。L1 缺失时才访问 L2，L2 缺失时才访问主存。蓝色是这一步新加入的部分。](fig/twolevel.svg){width=88%}

这一步需要把缓存的参数从常量改成数据，才能创建两个不同的缓存。一级缓存取 32 KiB、4 路、命中时间 4 个周期，二级缓存取 256 KiB、8 路、命中时间 12 个周期。

```c
enum { MEM_TIME = 100, BLOCK_BITS = 6, LEVELS = 2 };

typedef struct { int valid, dirty; uint32_t tag; uint64_t used; } Line;
typedef struct {
  int sets, ways, hit_time;
  Line *lines;
  long hits, misses;                           // 只统计处理器发出的访问，不含下级写回
} Cache;

static Line l1_lines[128 * 4], l2_lines[512 * 8];
static Cache cache[LEVELS] = {
  { .sets = 128, .ways = 4, .hit_time = 4,  .lines = l1_lines },   // L1：32 KiB，4 路，命中时间 4 周期
  { .sets = 512, .ways = 8, .hit_time = 12, .lines = l2_lines },   // L2：256 KiB，8 路，命中时间 12 周期
};
static uint64_t now;
static long accesses, cycles;
```

`access_level` 访问第 lvl 级缓存并返回花费的周期数，缺失时递归地访问下一级。被替换出来的脏块写入下一级，我们假定有写缓冲吸收这部分时间，所以只写入、不计时，也不计入下一级的命中统计，参数 `demand` 就是用来区分这两种情形的。

```c
// 访问第 lvl 级缓存，返回这次访问花的周期数。demand 为 0 表示这是下级写回，不计入统计。
static int access_level(int lvl, uint32_t addr, int is_write, int demand) {
  if (lvl == LEVELS) return MEM_TIME;
  Cache *c = &cache[lvl];
  uint32_t block = addr >> BLOCK_BITS;
  uint32_t index = block % c->sets, tag = block / c->sets;
  Line *set = &c->lines[index * c->ways];
  now++;
  Line *victim = &set[0];
  for (int w = 0; w < c->ways; w++) {
    Line *l = &set[w];
    if (l->valid && l->tag == tag) {
      if (demand) c->hits++;
      l->used = now;
      if (is_write) l->dirty = 1;
      return c->hit_time;
    }
    if (l->used < victim->used) victim = l;
  }
  if (demand) c->misses++;
  if (victim->valid && victim->dirty)          // 脏块写入下一级；写缓冲吸收这部分时间
    access_level(lvl + 1, (victim->tag * c->sets + index) << BLOCK_BITS, 1, 0);
  int t = c->hit_time + access_level(lvl + 1, addr, 0, demand);   // 缺失时到下一级取块
  victim->valid = 1;
  victim->dirty = is_write;
  victim->tag = tag;
  victim->used = now;
  return t;
}

void cache_access(int is_write, uint32_t addr) {
  accesses++;
  cycles += access_level(0, addr, is_write, 1);
}
```

`report` 同时打印测得的平均访存时间和用公式算出的值，两者相等，说明模拟器的计时与公式一致。对 128×128 的朴素矩阵乘法，一级缓存的缺失率是 50.7%，但二级缓存几乎全部接住了，局部缺失率只有 0.29%，因为 B 矩阵的 128 KiB 放得进 256 KiB 的二级缓存。平均访存时间是 10.2 个周期，是只有一级缓存时（55.1 个周期）的五分之一左右，约为基线的十分之一。再看分块的版本，一级缓存的缺失率只有 0.83%，二级缓存的局部缺失率反而有 16.6%，这是因为一级缓存已经接住了几乎所有能被接住的访问，剩下漏到二级的主要是第一次访问的块。把两者相乘，全局缺失率是 0.14%，平均访存时间是 4.2 个周期，几乎就是一级缓存的命中时间。

## 用访存记录比较循环次序和分块

前面几步已经用过 `trace.c` 里的行优先与列优先遍历。再看矩阵乘法。朴素的三重循环算 C 的每一个元素时，要读 A 的一整行和 B 的一整列。A 的一行是连续的，B 的一列却跨过 n 行，n 是 128 时，一列的步长是 1024 字节，每次访问都落到不同的块。

![8×8 矩阵按两种顺序遍历。每一行是一个块。行优先每个块连续用 8 次，列优先每个块被访问之后，要隔 7 次其他访问才会再被用到。](fig/traverse.svg){width=70%}

分块（blocking，也叫 tiling）改变循环的顺序。它把矩阵切成 b×b 的小块，每次只在三个小块之间做完整的乘加。一个 b×b 的小块被读进缓存之后，其中每个元素被使用 b 次，而不是 1 次。三个小块合起来只有 3b²×8 字节，b 取 16 时是 6 KiB，远小于 32 KiB，在这一步计算期间不会被换出。

![朴素与分块的矩阵乘法。分块让每一步用到的数据足够小，可以一直留在缓存里。](fig/tiling.svg){width=62%}

```c
void trace_blocked(int n, int b) {
  uint32_t A = 0, B = n * n * ELEM, C = 2 * n * n * ELEM;
  for (int ii = 0; ii < n; ii += b)
    for (int jj = 0; jj < n; jj += b)
      for (int kk = 0; kk < n; kk += b)
        for (int i = ii; i < ii + b; i++)
          for (int j = jj; j < jj + b; j++) {
            cache_access(LOAD, at(C, n, i, j));   // sum = C[i][j]
            for (int k = kk; k < kk + b; k++) {
              cache_access(LOAD, at(A, n, i, k));
              cache_access(LOAD, at(B, n, k, j));
            }
            cache_access(STORE, at(C, n, i, j));  // C[i][j] = sum
          }
```

下表是把同一份访存记录分别喂给第 1 步和第 4 步的模拟器得到的命中率，矩阵乘法取 128×128，块大小 b 取 16。

| 访存记录 | 第 1 步，直接映射 | 第 4 步，4 路 LRU 写回 | 第 4 步每次访存的周期数 |
|---|---|---|---|
| 256×256 按行遍历 | 87.5% | 87.5% | 16.5 |
| 256×256 按列遍历 | 0.0% | 0.0% | 104.0 |
| 128×128 朴素矩阵乘法 | 49.2% | 49.3% | 55.1 |
| 128×128 分块矩阵乘法 | 95.4% | 99.2% | 5.2 |

朴素矩阵乘法的命中率约一半，A 几乎全部命中，B 几乎全部缺失，两个操作各占一半的访问。分块之后命中率超过 99%，平均访存时间降到朴素版本的十分之一。直接映射下分块的效果稍差，只有 95.4%，因为每个块只有一个位置可去，小块内各行的块以及三个小块之间只要索引相同就会互相替换。在 `c5.c` 里把 `INDEX_BITS` 和 `WAYS` 改成 9 和 1，就得到一个同样容量的直接映射缓存，它在这份访存记录上的冲突缺失有 179952 次，而 4 路时只有 12880 次。表里的每个命中率都有对应的测试断言。

## 在真实机器上测出缓存的大小

模拟器给出的是我们设定的参数下的行为。真实的机器上，缓存有多大、各级延迟是多少，也可以用一个小程序测出来。它的原理是，用一个远小于某级缓存的数组反复访问，所有访问都在这一级命中，测得的就是这一级的延迟。数组大到放不进这一级，一部分访问就会落到下一级，平均延迟随之上升。把数组大小从小到大扫一遍，延迟曲线上的每一个台阶对应一级缓存。

测量程序 `chase.c` 用的是指针追逐（pointer chasing）。数组里每 64 字节放一个节点，节点里存放下一个要访问的节点的编号，这些编号连成一个随机的环。每一次访问的地址要等前一次访问的结果才知道，处理器无法把多次访问重叠起来，也无法预测下一个地址，所以每一步花的时间就是一次访存的延迟。随机的环由 Sattolo 算法产生，它给出的排列不含不动点；后面按这个排列首尾相接地连边，保证所有节点恰好落在同一个长度为 n 的环上。每个数组大小测五次，取其中最短的一次，以减少其他程序的干扰。

```c
static void make_cycle(Node *a, size_t n) {
  size_t *perm = malloc(n * sizeof *perm);
  for (size_t i = 0; i < n; i++) perm[i] = i;
  for (size_t i = n - 1; i > 0; i--) {
    size_t j = (size_t)rand() % i;
    size_t t = perm[i]; perm[i] = perm[j]; perm[j] = t;
  }
  for (size_t i = 0; i < n; i++) a[perm[i]].next = perm[(i + 1) % n];
  free(perm);
}

// 沿环走 steps 步，返回平均每步的纳秒数；取多次测量中最短的一次
static double measure(Node *a, size_t steps) {
  double best = 1e30;
  for (int t = 0; t < TRIALS; t++) {
    size_t p = 0;
    double t0 = now_ns();
    for (size_t i = 0; i < steps; i++) p = a[p].next;
    double dt = (now_ns() - t0) / steps;
    if (p == (size_t)-1) puts("");        // 让编译器不能把循环整个删掉
    if (dt < best) best = dt;
  }
  return best;
}
```

测量在一台 Google Cloud 上的 KVM 虚拟机里进行，处理器是 Intel Xeon 2.20 GHz（Broadwell 架构），Linux 6.12，gcc 14.2，编译命令是 `gcc -std=c11 -O2 chase.c`，用 `taskset -c 0` 绑定在一个逻辑核上运行。lscpu 报告每核的一级数据缓存为 32 KiB、二级缓存为 256 KiB，三级缓存 55 MiB 由整个处理器共享。数据保存在 `code/latency.csv`，机器和环境记录在 `code/latency-machine.txt`。这个程序的结果与机器有关，所以不在 `test.py` 里运行，`test.py` 只检查它能编译、数据文件的格式正确。

![在测量用的机器上，访问延迟随数组大小的变化。数据来自 code/latency.csv，每个点是五次测量中最短的一次。](fig/latency.svg){width=88%}

曲线很清楚地显示了台阶。数组不超过 32 KiB 时，每次访问约 2.3 纳秒，按 2.2 GHz 折算约 5 个周期，这是一级缓存的延迟。数组在 32 KiB 到 256 KiB 之间时，约 5.8 纳秒，约 13 个周期，这是二级缓存。超过 256 KiB 之后曲线不再是平台，而是逐渐上升，因为这时一部分访问落到了更下一级。数组超过 3 MiB 之后，延迟一下子升到约 107 纳秒并保持不变，这是主存的延迟，约两百三十个周期。与模拟器里取的 4、12 和 100 个周期相比，一级、二级的延迟相近，主存的延迟则大了一倍多。

有两点要注意。第一，lscpu 报告的三级缓存是 55 MiB，曲线却在约 3 MiB 就到达了主存的水平。这台机器是虚拟机，三级缓存被同一块物理处理器上的其他租户共享，这个程序实际能用的部分远小于标称容量，我们没有办法在虚拟机里确认具体的原因。第二，数组很大时，每次访问还要把虚拟地址翻译成物理地址，翻译用到的页表项也有自己的缓存，叫 TLB（见 3.3.4），随机访问大数组时它也会缺失，曲线在 256 KiB 到 3 MiB 之间的逐渐上升里有它的贡献。这两点都说明，一台机器的标称参数与一个程序实际感受到的行为可以相差很多，测量比查手册更可靠。

## 参考来源

- Carnegie Mellon University 15-213《Introduction to Computer Systems》：Cache Memories 一讲，以及 Cache Lab 的实验说明。
- UC Berkeley CS61C《Great Ideas in Computer Architecture》：Caches 系列各讲，以及课程笔记中的 Average Memory Access Time 和 Cache Terminology 各节。
- ETH Zürich《Computer Architecture》：Memory Hierarchy and Caches 与 Cache Design and Management 两讲，以及实验《Simulating and Exploring Cache Behavior》。
- 南京大学《计算机系统基础》实验：缓存的相关讲义与缓存模拟器实验。
- Randal E. Bryant 和 David R. O'Hallaron，《Computer Systems: A Programmer's Perspective》第 3 版，第 6 章 “The Memory Hierarchy”。
- John L. Hennessy 和 David A. Patterson，《Computer Architecture: A Quantitative Approach》，附录 B “Review of Memory Hierarchy”。
- M. V. Wilkes，“Slave Memories and Dynamic Storage Allocation”，IEEE Transactions on Electronic Computers，1965，最早提出自动管理的小型快速存储器。
- Mark D. Hill 和 Alan J. Smith，“Evaluating Associativity in CPU Caches”，IEEE Transactions on Computers，1989，缺失三分类的来源。
- Monica S. Lam、Edward E. Rothberg 和 Michael E. Wolf，“The Cache Performance and Optimizations of Blocked Algorithms”，ASPLOS 1991。
- Ulrich Drepper，“What Every Programmer Should Know About Memory”，2007，访问延迟随工作集大小变化的测量方法。
- Larry McVoy 和 Carl Staelin，“lmbench: Portable Tools for Performance Analysis”，USENIX 1996，用指针追逐测量延迟的方法。
- Sandra Sattolo，“An algorithm to generate a random cyclic permutation”，Information Processing Letters，1986。

本小节的图均为本书自绘，源文件在 `fig/` 目录，代码和测量数据在 `code/` 目录。
