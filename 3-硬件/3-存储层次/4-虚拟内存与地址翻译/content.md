# 虚拟内存与地址翻译

程序里的指针是怎样变成内存芯片上的一个位置的？在最简单的机器上，指针的值就是物理地址。但只要同时运行两个程序，或者想让一个程序用上比物理内存更大的地址空间，这个等同关系就必须打破：程序使用的是虚拟地址，硬件在每一次访存时把它翻译成物理地址。负责这件事的硬件叫作内存管理单元（memory management unit，MMU）。本小节在“计算机组成与单周期处理器”一小节最后得到的 C 模拟器上加入一个 MMU，从没有翻译的机器出发，依次加入基址与界限、单级页表、RISC-V Sv32 的两级页表、页表项里的权限位、转译后备缓冲（translation lookaside buffer，TLB）和 4 MiB 的大页，最后用图和文字讨论缓存应当用虚拟地址还是物理地址寻址，以及翻译本身的开销。

这里关注的是硬件一侧，也就是翻译的格式、遍历的过程和加速的部件。缺页以后操作系统怎样分配物理页、怎样换入换出、怎样选择被置换的页，属于“操作系统”一节，这里只在需要时指出异常是怎样交到操作系统手里的。缓存的组织见“存储层次与缓存基础”小节。

## 没有翻译：两个程序共用同一块内存

先看没有 MMU 的机器。模拟器在上一小节的基础上做两处改动。其一，指令存储器和数据存储器合并成一块 16 MiB 的物理内存 `mem`，因为页表也要放在内存里，处理器必须能够读它。其二，取指、读数据和写数据都先经过一个函数 `translate`，它把虚拟地址翻译成物理地址；翻译失败时，函数已经进入了异常，调用者只需放弃这条指令。这一阶段的 `translate` 什么也不做：

```c
// 把虚拟地址翻译成物理地址。成功时返回 1；失败时已经进入异常，返回 0。
static int translate(uint32_t va, int acc, uint64_t *pa) {
  (void)acc;
  *pa = va;                                // 这一阶段没有翻译，虚拟地址就是物理地址
  return 1;
}
```

访存分三种：取指、读和写。它们出错时进入的异常编号不同，RISC-V 特权级手册规定取指访问异常为 1，读访问异常为 5，写访问异常为 7。物理地址超出内存范围就是这样的访问异常。三种访存由下面几个函数统一处理，`mtval` 这个新的控制状态寄存器记录出错的地址，处理程序可以据此判断原因：

```c
enum { ACC_X, ACC_R, ACC_W };              // 访问的类型：取指、读、写
static const uint32_t ACCESS_FAULT[] = { 1, 5, 7 };   // 对应的访问异常编号
```

```c
// 按虚拟地址访问内存中的一个字，取指、读和写都经由这里。
static int access_word(uint32_t va, int acc, uint32_t **w) {
  uint64_t pa;
  if (!translate(va, acc, &pa)) return 0;
  if (pa >= MEM_SIZE) { trap(ACCESS_FAULT[acc], va); return 0; }   // 物理地址不存在
  *w = &mem[pa / 4];
  return 1;
}
static int load_word(uint32_t va, int acc, uint32_t *v) {
  uint32_t *w;
  if (!access_word(va, acc, &w)) return 0;
  *v = *w;
  return 1;
}
static int store_word(uint32_t va, uint32_t v) {
  uint32_t *w;
  if (!access_word(va, ACC_W, &w)) return 0;
  *w = v;
  return 1;
}
```

`step` 里只需把原来直接读写存储器的地方换成这几个函数。有一个细节：上一小节的数据通路每一条指令都读一次数据存储器，用不用由选择器决定。现在读操作可能出错，所以只有 `lw` 才读，只有 `sw` 才写：

```c
  if (c.wbsel == WB_MEM && !load_word(alu, ACC_R, &rdata)) return;   // 只有 lw 读内存
  if (c.memrw && !store_word(alu, x[rs2])) return;                   // 只有 sw 写内存
```

`test.py` 用它复现了没有翻译时的问题。程序 A 放在地址 0x1000，程序 B 放在 0x2000，两个程序都往地址 0x400 写自己的数据。A 先写入 111，B 再写入 222，A 回头读到的是 222。每个程序在编写时都必须知道别的程序用了哪些地址，这在两个程序互不相识时是办不到的。

![没有翻译时，两个程序的虚拟地址就是物理地址，对同一个地址的写入互相覆盖。](fig/conflict.svg){width=60%}

## 基址与界限：每个程序一块连续区域

最简单的补救是给每个程序一块连续的物理区域，并让程序看到的地址从 0 开始。硬件需要两个寄存器：基址（base）保存这块区域的起点，界限（bound）保存它的大小。每次访存时，硬件先检查虚拟地址是否小于界限，越界就触发异常，不越界则加上基址得到物理地址。早期的分时系统和大型机就是这样做的。

模拟器里要加入的东西比图上多一点。基址和界限是只有操作系统才能改的寄存器，所以需要区分特权级：处理器分为用户态（U）、监管态（S）和机器态（M），复位后处于机器态，机器态下不做翻译，操作系统的代码和异常处理程序因此不受翻译的约束。异常总是切换到机器态，`mstatus` 的 MPP 字段记下陷入之前的特权级，`mret` 把它恢复回来，于是操作系统用一条 `mret` 就能把控制交给用户程序。`ecall` 的异常编号也随特权级变化，用户态、监管态、机器态分别是 8、9、11。CSR 的编号里还含有最低特权级，用户态执行 `csrrw` 就是非法指令。基址和界限用自定义的 CSR 0x7c0 与 0x7c1 实现。关键的 `translate` 是这样的：

```c
static int translate(uint32_t va, int acc, uint64_t *pa) {
  if (priv == PRIV_M) { *pa = va; return 1; }      // 机器态不翻译
  if (va >= bound) { trap(ACCESS_FAULT[acc], va); return 0; }   // 越界
  *pa = (uint64_t)base + va;               // 虚拟地址加上基址就是物理地址
  return 1;
}
```

模拟器的改动还包括 `trap` 和 `mret`：

```c
static void trap(uint32_t cause, uint32_t tval) {   // 进入异常时记下现场，跳到处理程序
  mepc = pc;
  mcause = cause;
  mtval = tval;
  mstatus = (mstatus & ~(3u << 11)) | priv << 11;   // mstatus.MPP 记下陷入之前的特权级
  priv = PRIV_M;                           // 异常总是由机器态处理
  pc = mtvec;
}
```

![基址与界限。蓝色是这一步新加入的检查和加法。](fig/bound.svg){width=75%}

测试程序让两个进程使用同样的虚拟地址 0x100，进程 A 的基址是 0x10000，进程 B 的是 0x20000。两个进程各写各的，物理内存里 0x10100 是 111，0x20100 是 222，互不干扰。进程 A 去读超出界限的 0x5000，得到读访问异常，`mtval` 记下的就是 0x5000。

基址与界限简单，但有两个根本的缺点。一是一块区域必须是连续的，程序的堆和栈要向相反方向增长时就得预留大片空闲，空间浪费严重，进程不断创建和退出以后，空闲内存还会被切成许多无法利用的碎片。二是进程之间无法共享一部分内存，例如同一份库代码。后来的分段把一个进程的地址空间切成若干段，每段有自己的基址和界限，缓解了前一个问题，但没有消除碎片，今天的体系结构中分段已经基本退出了舞台。解决这些问题的办法是把内存切成固定大小的页。

## 分页：用页表做任意的映射

分页把虚拟地址空间和物理内存都切成 4 KiB 的页，物理一侧的页叫页帧（page frame）。虚拟地址分成两部分：高 20 位是虚拟页号（virtual page number，VPN），低 12 位是页内偏移。硬件用页表（page table）把虚拟页号映射到物理页号（physical page number，PPN），页内偏移原样保留。页表放在内存里，每个虚拟页对应一个页表项（page table entry，PTE）。最简单的页表是一维数组，用虚拟页号作下标；一个表项 4 字节，其中第 31 到 10 位是物理页号，最低位是有效位 V，V 为 0 表示这一页没有映射。页表自己放在哪里，由一个寄存器保存，这一步用自定义的 CSR 0x7c0（`ptbr`）。

```c
// 把虚拟地址翻译成物理地址。成功时返回 1；失败时已经进入异常，返回 0。
static int translate(uint32_t va, int acc, uint64_t *pa) {
  if (priv == PRIV_M || ptbr == 0) { *pa = va; return 1; }   // 机器态或未设置页表时不翻译
  uint32_t pte;
  uint64_t pte_addr = (uint64_t)ptbr << 12 | (va >> 12) * 4;   // 以虚拟页号为下标查页表
  if (!read_pte(pte_addr, acc, va, &pte)) return 0;
  if (!(pte & PTE_V)) { trap(PAGE_FAULT[acc], va); return 0; } // 该页没有映射
  *pa = (uint64_t)(pte >> 10) << 12 | BITS(va, 11, 0);         // 物理页号拼上页内偏移
  return 1;
}
```

![单级页表。蓝色是这一步新加入的页表和查表过程。](fig/paging.svg){width=70%}

与基址界限相比，页表可以把任意一个虚拟页映射到任意一个物理页帧，物理内存不再需要连续，两个进程要共享内存时，只要让两张页表里的表项指向同一个页帧。访问没有映射的页则触发缺页异常（page fault），RISC-V 规定取指、读、写缺页异常的编号分别是 12、13、15；这个异常要交给操作系统，由它决定是分配一个页帧、从磁盘取回数据，还是终止程序（见“操作系统”一节）。

`test.py` 把虚拟页 0 和 1 分别映射到物理页帧 0x50 和 0x60，程序读写虚拟页 1 的数据落在物理地址 0x60000 起的页帧里；访问没有映射的虚拟页 2 得到缺页异常，`mtval` 是 0x2000。测试还数出了一个代价：每一次访存，包括取指，都多读了一次页表项。

单级页表还有一个严重的问题，它的大小。32 位地址空间有 2#super[20] 个页，每个页表项 4 字节，一张页表就是 4 MiB，而且每个进程一张。可是绝大多数进程只用了地址空间中很小的几个区域，页表里绝大部分表项是空的。能不能让页表也按需分配？

## RISC-V Sv32：两级页表

办法是把页表也分页，形成树形的结构。RISC-V 在 32 位的 Sv32 方案里这样划分 32 位的虚拟地址：第 31 到 22 位是 VPN[1]，第 21 到 12 位是 VPN[0]，第 11 到 0 位是页内偏移。两个 VPN 各有 10 位，所以每一级页表恰好有 1024 个表项，每项 4 字节，一张页表正好是一个 4 KiB 的页。物理地址有 34 位，比虚拟地址多 2 位，这样 32 位的机器也可以安装超过 4 GiB 的内存。

![Sv32 的虚拟地址与物理地址的划分。](fig/sv32-va.svg){width=88%}

翻译从 `satp` 寄存器开始。它是监管态用来控制地址翻译的寄存器：最高位 MODE 为 1 表示启用 Sv32，为 0 表示不翻译；第 30 到 22 位是地址空间标识符（address space identifier，ASID），下面讲 TLB 时会用到；低 22 位是根页表所在页帧的物理页号。

![satp 寄存器的格式。](fig/sv32-satp.svg){width=88%}

页表项的格式也有了定义。第 31 到 10 位是物理页号，分成 12 位的 PPN[1] 和 10 位的 PPN[0]；低 8 位是标志位，V 表示表项有效，R、W、X 分别表示该页可读、可写、可执行，U 表示用户态可访问，G 表示全局映射，A 表示该页被访问过，D 表示该页被写过；第 9、8 位 RSW 留给操作系统自行使用。这一步只用到其中的 V、R、W、X 和物理页号。

![Sv32 的页表项。蓝色是这一步用到的字段。](fig/sv32-pte3.svg){width=88%}

R、W、X 在这里有双重作用。三者不全为 0 时，这个表项是叶子，它的物理页号指向被映射的页；三者全为 0 而 V 为 1 时，这个表项是指针，物理页号指向下一级页表。R 为 0 而 W 为 1 是保留的编码，用它会触发缺页异常。于是遍历过程是一个两次迭代的循环：从根页表开始，用 VPN[1] 作下标读出表项；是指针就带着它的物理页号去读第 0 级页表，用 VPN[0] 作下标读出表项；这一次必须是叶子。遍历中读到无效的表项、保留的编码，或者在第 0 级还是指针，都触发缺页异常：

```c
static int walk(uint32_t va, int acc, uint32_t *leaf) {
  uint64_t table = (uint64_t)BITS(satp, 21, 0) << 12;   // 根页表的物理地址
  for (int level = 1; level >= 0; level--) {
    uint32_t pte, vpn = level ? BITS(va, 31, 22) : BITS(va, 21, 12);
    if (!read_pte(table + vpn * 4, acc, va, &pte)) return 0;
    if (!(pte & PTE_V) || (!(pte & PTE_R) && (pte & PTE_W))) break;   // 无效或保留的编码
    if (pte & (PTE_R | PTE_W | PTE_X)) {                 // R、W、X 不全为 0：这是叶子
      if (level == 1) break;                             // 4 MiB 的大页留到最后一步
      *leaf = pte;
      return 1;
    }
    table = (uint64_t)(pte >> 10) << 12;                 // 否则指向下一级页表
  }
  trap(PAGE_FAULT[acc], va);
  return 0;
}
```

```c
// 把虚拟地址翻译成物理地址。成功时返回 1；失败时已经进入异常，返回 0。
static int translate(uint32_t va, int acc, uint64_t *pa) {
  if (priv == PRIV_M || !(satp >> 31)) { *pa = va; return 1; }   // 机器态或 MODE 为 0 时不翻译
  uint32_t pte;
  if (!walk(va, acc, &pte)) return 0;
  *pa = (uint64_t)(pte >> 10) << 12 | BITS(va, 11, 0);           // 物理页号拼上页内偏移
  return 1;
}
```

![Sv32 的两级页表遍历。](fig/walk.svg){width=75%}

两级页表为什么省空间？根页表永远是一个页（4 KiB）。第 0 级页表只在需要时才分配：一个进程只用了几个区域，就只需要根页表加上少数几张第 0 级页表，每张覆盖 4 MiB 的虚拟地址。代价是每次翻译要读两次内存，所以 `test.py` 里每一次访存的页表读取次数从上一步的 1 次变成了 2 次。测试用 Python 在物理内存里构造页表，把代码放在虚拟地址 0x400000，数据放在 0x801000，两者的 VPN[1] 不同，分属两张第 0 级页表。

## 页表项里的权限位与缺页异常

页表不仅回答“映射到哪里”，还回答“允许怎样访问”。叶子表项里的 R、W、X 规定页能否被读、写、执行；U 位区分用户页和监管页。用户态只能访问 U 为 1 的页，监管态则相反，它默认不能访问 U 为 1 的页，除非 `mstatus` 的 SUM 位为 1，而且无论 SUM 如何设置，监管态都不能执行用户页中的代码，这是为了防止操作系统被诱骗去执行用户提供的代码。A 位和 D 位记录页有没有被访问或被写过，操作系统用它们决定页面置换。RISC-V 允许两种实现：硬件在访问时自己置位，或者发现 A 为 0（写时 D 为 0）就触发缺页异常，由软件置位后重试。这里采用后一种，因为它更简单。

![Sv32 的页表项。蓝色是这一步新用到的字段。](fig/sv32-pte4.svg){width=88%}

```c
// 检查叶子页表项是否允许当前特权级进行这次访问。
static int permitted(uint32_t pte, int acc) {
  int allowed = acc == ACC_X ? pte & PTE_X : acc == ACC_R ? pte & PTE_R : pte & PTE_W;
  if (!allowed) return 0;
  if (priv == PRIV_U && !(pte & PTE_U)) return 0;          // 用户态只能访问 U 页
  if (priv == PRIV_S && (pte & PTE_U) &&                   // 监管态不能执行 U 页里的代码，
      (acc == ACC_X || !(mstatus & MSTATUS_SUM))) return 0;   // 读写 U 页还要 SUM 位允许
  if (!(pte & PTE_A) || (acc == ACC_W && !(pte & PTE_D))) return 0;   // A、D 位交给软件维护
  return 1;
}
```

`translate` 在遍历之后多做一件事：权限不够就触发缺页异常，编号仍然按访问的类型选取。

```c
static int translate(uint32_t va, int acc, uint64_t *pa) {
  if (priv == PRIV_M || !(satp >> 31)) { *pa = va; return 1; }   // 机器态或 MODE 为 0 时不翻译
  uint32_t pte;
  if (!walk(va, acc, &pte)) return 0;
  if (!permitted(pte, acc)) { trap(PAGE_FAULT[acc], va); return 0; }   // 权限不够
  *pa = (uint64_t)(pte >> 10) << 12 | BITS(va, 11, 0);           // 物理页号拼上页内偏移
  return 1;
}
```

测试用一张页表里的八种页逐一检验：用户态读写可读写页、读只读页都成功；写只读页触发写缺页异常（编号 15），读监管页触发读缺页异常（13），跳到没有 X 位的数据页取指触发取指缺页异常（12）；A 位为 0 的页读时缺页，D 位为 0 的页可读，但写时缺页。监管态的几个测试说明 SUM 位只放开读写，不放开取指。

测试里还有一个完整的缺页流程：用户程序读一个没有映射的页，处理程序（运行在机器态）发现是这一页，把页表项写好，然后 `mret`。因为 `mepc` 保存的是出错的那条指令，处理程序返回后这条指令被重新执行，这一次就成功了。真实的操作系统要在处理程序里做的事情复杂得多，但硬件一侧的合同就是这样：异常是精确的，出错的指令没有留下任何副作用，补好原因之后可以重新执行它。

## TLB：把翻译的结果缓存起来

两级页表使每次访存变成三次内存访问：两次读页表项，一次读数据。程序的访问有很强的局部性，同一个页往往被连续访问许多次，所以把最近用过的翻译缓存起来很划算。这个缓存叫 TLB，它的每个表项保存虚拟页号、对应的叶子页表项（包括物理页号和各个权限位），以及稍后讨论的 ASID。TLB 通常是全相联或者高度组相联的小结构，一级 TLB 有几十个表项，在流水线里和缓存的访问同时进行；硬件中所有表项并行比较，C 里用循环代替。

![TLB 在翻译路径中的位置。命中时不必访问页表。](fig/tlb-hit.svg){width=80%}

`translate` 先在 TLB 里找，命中时直接用其中的表项，缺失时才遍历页表，并把结果填入 TLB。权限检查在命中时同样要做。模拟器统计了命中和缺失的次数，也统计了读页表项的次数：

```c
#define TLB_SIZE 8
typedef struct { int valid; uint32_t asid, vpn, pte; } TlbEntry;   // 一个表项缓存一次翻译的结果
static TlbEntry tlb[TLB_SIZE];             // 全相联的 TLB
static int tlb_victim;                     // 下一个被替换的表项，各项轮流被替换

// 把虚拟地址翻译成物理地址。成功时返回 1；失败时已经进入异常，返回 0。
static int translate(uint32_t va, int acc, uint64_t *pa) {
  if (priv == PRIV_M || !(satp >> 31)) { *pa = va; return 1; }   // 机器态或 MODE 为 0 时不翻译
  uint32_t asid = BITS(satp, 30, 22), vpn = va >> 12, pte;
  TlbEntry *e = 0;
  for (int i = 0; i < TLB_SIZE; i++)       // 硬件中各表项同时比较，这里逐项检查
    if (tlb[i].valid && tlb[i].asid == asid && tlb[i].vpn == vpn) e = &tlb[i];
  if (e) {
    tlb_hits++;
    pte = e->pte;                          // 命中：不必访问页表
  } else {
    tlb_misses++;
    if (!walk(va, acc, &pte)) return 0;    // 缺失：遍历页表
  }
  if (!permitted(pte, acc)) { trap(PAGE_FAULT[acc], va); return 0; }   // 权限检查对命中同样要做
  if (!e) {                                // 遍历成功且权限允许，才把结果填入 TLB
    tlb[tlb_victim] = (TlbEntry){ 1, asid, vpn, pte };
    tlb_victim = (tlb_victim + 1) % TLB_SIZE;
  }
  *pa = (uint64_t)(pte >> 10) << 12 | BITS(va, 11, 0);           // 物理页号拼上页内偏移
  return 1;
}
```

测试程序按顺序读数据，工作集（程序在一段时间内用到的页）小的时候，只有最初的几次访问缺失。例如工作集是 4 页时，8 个表项的 TLB 里总共只有 5 次缺失，包括 1 次取指令所在的页，命中率为 99.35%。工作集增加到 12 页，超过了 TLB 的容量，每次读数据都缺失，命中率降到 87.88%。这里的命中率包含了取指，所以看起来仍然很高，但每次缺失都要付出两次内存访问的代价。

![TLB 缺失时，由页表遍历器读页表项，把结果填入 TLB 后重试。蓝色是缺失的路径。](fig/tlb-miss.svg){width=80%}

TLB 缺失由谁处理，不同的体系结构有不同的选择。x86 和 RISC-V 的大多数实现由硬件遍历器自动遍历页表，对软件透明；早期的 MIPS 和 SPARC 则让软件处理缺失，页表的格式由操作系统自己定义，更灵活，但每次缺失要付出陷入操作系统的代价。

TLB 是页表的缓存，却没有任何机制让它自动与页表保持一致。当操作系统修改页表项时，TLB 里的旧表项可能还在，所以 RISC-V 提供 `sfence.vma` 指令，它的两个操作数可以限定只作废某个虚拟页或者某个 ASID 的表项，不给操作数就作废全部。

```c
// sfence.vma：rs1 不为 x0 时只作废该虚拟页的表项，rs2 不为 x0 时只作废该 ASID 的表项。
static void sfence_vma(uint32_t rs1, uint32_t rs2) {
  for (int i = 0; i < TLB_SIZE; i++)
    if ((rs1 == 0 || tlb[i].vpn == x[rs1] >> 12) && (rs2 == 0 || tlb[i].asid == x[rs2]))
      tlb[i].valid = 0;
}
```

测试证明了这一点：处理程序把某个页重新映射到另一个页帧，如果没有执行 `sfence.vma`，用户程序再读这个地址仍然读到旧页帧的数据；执行之后才读到新数据。

另一种需要作废 TLB 的场合是切换进程。不同进程使用同样的虚拟地址，却映射到不同的物理页，如果每次切换都清空 TLB，新进程一开始的访问全部缺失。ASID 提供了更好的办法：每个进程分到一个编号，写在 `satp` 里，TLB 表项记下自己属于哪个 ASID，查找时只有 ASID 和当前 `satp` 相同的表项才会命中。测试里两个进程的代码和数据使用同样的虚拟地址，ASID 分别是 1 和 2，不执行 `sfence.vma` 也各自读到自己的数据；如果两者的 ASID 相同却不作废，新进程会用到旧进程留下的表项，甚至执行旧进程的代码。多核处理器里还有一个更麻烦的问题：一个核修改了页表，其他核的 TLB 里也可能有旧表项，需要通知它们，这叫 TLB 击落（TLB shootdown），通常由软件通过核间中断完成。

## 大页：用一个表项映射更大的区域

TLB 的容量有限，而程序的工作集越来越大。要让同样多的表项覆盖更多的内存，办法之一是加大页本身。Sv32 允许叶子出现在第一级页表，这样的叶子映射的是一块 4 MiB 的大页（superpage），它的物理起始地址必须是 4 MiB 的整数倍，也就是 PPN[0] 必须为 0，否则触发缺页异常。大页没有第 0 级页表，虚拟地址的低 22 位整体作为页内偏移，遍历在第一级就停止了。

![Sv32 的 4 MiB 大页。蓝色是和上一步不同的部分。](fig/superpage.svg){width=70%}

模拟器的改动不多。`walk` 在叶子上检查对齐，并记下叶子所在的级；TLB 的表项也记下这一级，比较时大页只比较 VPN[1]；翻译出物理地址时，大页的页内偏移有 22 位：

```c
    if (pte & (PTE_R | PTE_W | PTE_X)) {                 // R、W、X 不全为 0：这是叶子
      if (level == 1 && BITS(pte, 19, 10) != 0) break;   // 大页的物理地址必须按 4 MiB 对齐
      *leaf = pte;
      *leaf_level = level;                               // 叶子在第 1 级就是 4 MiB 的大页
      return 1;
    }
```

```c
static int translate(uint32_t va, int acc, uint64_t *pa) {
  if (priv == PRIV_M || !(satp >> 31)) { *pa = va; return 1; }   // 机器态或 MODE 为 0 时不翻译
  uint32_t asid = BITS(satp, 30, 22), vpn = va >> 12, pte;
  int level;
  TlbEntry *e = 0;
  for (int i = 0; i < TLB_SIZE; i++)       // 硬件中各表项同时比较，这里逐项检查
    if (tlb[i].valid && tlb[i].asid == asid &&
        ((tlb[i].vpn ^ vpn) >> (10 * tlb[i].level)) == 0) e = &tlb[i];   // 大页只比较第 1 级的虚拟页号
  if (e) {
    tlb_hits++;
    pte = e->pte;                          // 命中：不必访问页表
    level = e->level;
  } else {
    tlb_misses++;
    if (!walk(va, acc, &pte, &level)) return 0;    // 缺失：遍历页表
  }
  if (!permitted(pte, acc)) { trap(PAGE_FAULT[acc], va); return 0; }   // 权限检查对命中同样要做
  if (!e) {                                // 遍历成功且权限允许，才把结果填入 TLB
    tlb[tlb_victim] = (TlbEntry){ 1, level, asid, vpn, pte };
    tlb_victim = (tlb_victim + 1) % TLB_SIZE;
  }
  uint32_t offset = level ? BITS(va, 21, 0) : BITS(va, 11, 0);   // 大页的页内偏移有 22 位
  *pa = (uint64_t)(pte >> 10) << 12 | offset;
  return 1;
}
```

测试程序依次读相隔 4 KiB 的 32 个页。数据区用 4 KiB 页映射时，TLB 缺失 37 次，每次缺失读两次页表项；用一个大页映射后只缺失 2 次，其中一次是代码页，另一次是整个数据区，页表遍历也只读一级。操作系统因此倾向于把大块、连续使用的内存，例如内核本身或者数据库的缓冲池，映射成大页。Sv39 的大页有 2 MiB 和 1 GiB 两种，x86-64 也是同样的大小。大页的代价是分配时要找到物理上连续而且对齐的一整块内存，内存碎片多了就找不到；同一个大页内的权限也不能分别设置。

## 缓存用虚拟地址还是物理地址

处理器的一级缓存也要用地址去找数据，这个地址是虚拟的还是物理的？如果用物理地址，必须先翻译再访问缓存，TLB 的延迟直接加在缓存访问上。如果用虚拟地址索引和比较标记，就不需要等翻译，但有两个麻烦：不同进程的同一个虚拟地址指向不同的数据，切换进程时必须作废整个缓存；同一个物理页被映射到两个不同的虚拟地址（别名，alias）时，缓存里会有同一份数据的两个副本，写其中一个另一个就陈旧了。

现代处理器的一级缓存多采用折中的办法，虚拟索引、物理标记（virtually indexed, physically tagged，VIPT）。页内偏移在翻译前后不变，如果缓存的组索引和块内偏移完全落在页内偏移的 12 位里，就可以直接用这几位去取缓存组，同时让 TLB 翻译出物理页号；等缓存把这一组的标记读出来，物理页号也已经算好，用它比较标记即可。翻译和缓存访问并行，缓存里存的又是物理标记，不存在别名问题。

![VIPT 缓存。组索引只用页内偏移，因此可以和 TLB 的翻译同时进行。蓝色是缓存部分。](fig/vipt.svg){width=65%}

这个办法对缓存的容量有一个约束：组索引加块内偏移不能超过页内偏移的位数，也就是缓存的每一路不能超过一个页的大小（4 KiB）。所以一级缓存要增大容量，只能增加相联度。例如 32 KiB、8 路组相联、块大小 64 字节的缓存，每一路正好 4 KiB（本章模拟器里那个 32 KiB 四路的一级缓存每路 8 KiB，按这个约束就做不成虚拟索引），索引加偏移是 12 位，恰好满足约束。

## 翻译的开销与新的翻译机制

TLB 命中时翻译几乎免费，缺失时才有代价。Sv32 缺失读 2 次页表项，Sv39 读 3 次，Sv48 读 4 次；虚拟化环境下，客户操作系统的页表遍历中，每一次读客户页表项自己又要经过宿主机页表的翻译，嵌套的两维遍历在四级页表时最多需要 24 次内存访问。

![一次访存在不同情形下需要的内存访问次数。蓝色是为翻译而多读的页表项。](fig/cost.svg){width=80%}

对付这个代价，工业界和学术界采用了许多办法。硬件遍历器通常有自己的小缓存，保存上层页表项（页表遍历缓存），使缺失时往往只需读最后一级。二级 TLB 容量更大，几千个表项。大页和连续页合并把一个表项覆盖得更多。研究中的新机制则试图改变翻译的结构：用哈希页表代替树形页表，使遍历的访存次数固定；为程序中少数几个大块的连续区域直接配备范围转换寄存器，绕过页表；让缓存先使用虚拟地址，把翻译推迟到数据真的要去内存时才做。它们各有利弊，这里只点到为止。

## 参考来源

- CMU 15-213 Introduction to Computer Systems（2026 秋）Lecture 11 与 Lecture 12，讲授虚拟内存的概念与细节；UC Berkeley CS61C 的 Virtual Memory 与 TLB 讲义
- UC Berkeley CS162 Operating Systems and Systems Programming（2026 秋）Lecture 14 至 Lecture 16，讲授地址翻译、TLB 与按需调页
- ETH Zürich 的 Computer Architecture 与 Digital Design and Computer Architecture 课程中关于 Virtual Memory 的讲义
- MIT 6.1810 Operating System Engineering 的 Page tables 讲义与 Lab: Page tables，以及 xv6 在 RISC-V 上使用 Sv39 的实现
- 南京大学《计算机系统基础》实验（ICS PA）2026 版 4.2、4.3 的讲义，其中讲到分页与虚存管理
- RISC-V International：《The RISC-V Instruction Set Manual, Volume II: Privileged Architecture》中 Supervisor-Level ISA 一章，包括 satp 寄存器、Sv32 的虚拟地址与页表项格式、地址翻译过程、sfence.vma 指令；Machine-Level ISA 一章中 mcause 的异常编号、mstatus 与 mtval
- Hennessy 与 Patterson：《Computer Architecture: A Quantitative Approach》中关于虚拟内存与 TLB 的附录与章节，其中讲到 VIPT 缓存对容量的约束
- Bhargava 等：Accelerating Two-Dimensional Page Walks for Virtualized Systems，ASPLOS 2008，讲嵌套页表遍历的访存次数与页表遍历缓存

本小节的图均为本书自绘，源文件在 `fig/` 目录；代码在 `code/` 目录。
