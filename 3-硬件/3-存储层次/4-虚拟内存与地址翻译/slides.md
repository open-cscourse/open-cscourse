# 虚拟内存与地址翻译

## 没有翻译时两个程序互相覆盖

<!-- 大纲 共享内存与基址界限 -->

::: {.并排 left=45%}
![](fig/conflict.svg){width=100%}

```c
static int translate(uint32_t va, int acc, uint64_t *pa) {
  (void)acc;
  *pa = va;
  return 1;
}
```
:::

物理内存统一存放指令和数据，访存都先经过 translate；这一阶段它什么也不做，两个程序写同一个地址就会互相覆盖。

## 基址与界限

::: {.并排 left=48%}
![](fig/bound.svg){width=100%}

```c
static int translate(uint32_t va, int acc, uint64_t *pa) {
  if (priv == PRIV_M) { *pa = va; return 1; }
  if (va >= bound) { trap(ACCESS_FAULT[acc], va); return 0; }
  *pa = (uint64_t)base + va;
  return 1;
}
```
:::

每个程序有自己的基址和界限，硬件检查越界后加上基址。越界触发访问异常，异常编号取指为 1、读为 5、写为 7。

## 分页与单级页表

<!-- 大纲 分页与 Sv32 两级页表 -->

::: {.并排 left=45%}
![](fig/paging.svg){width=100%}

```c
static int translate(uint32_t va, int acc, uint64_t *pa) {
  if (priv == PRIV_M || ptbr == 0) { *pa = va; return 1; }
  uint32_t pte;
  uint64_t pte_addr = (uint64_t)ptbr << 12 | (va >> 12) * 4;
  if (!read_pte(pte_addr, acc, va, &pte)) return 0;
  if (!(pte & PTE_V)) { trap(PAGE_FAULT[acc], va); return 0; }
  *pa = (uint64_t)(pte >> 10) << 12 | BITS(va, 11, 0);
  return 1;
}
```
:::

虚拟页号作下标查页表，得到物理页号，页内偏移不变。没有映射的页触发缺页异常，取指、读、写的编号分别是 12、13、15；但 32 位的页表就有 4 MiB。

## Sv32 的虚拟地址与 satp

![](fig/sv32-va.svg){width=62%}

![](fig/sv32-satp.svg){width=62%}

虚拟地址分成两个 10 位的页号和 12 位的页内偏移，每级页表正好占一个页。satp 的 MODE 位启用翻译，ASID 区分地址空间，低 22 位是根页表的物理页号。

## Sv32 的页表项

::: 上下
![](fig/sv32-pte3.svg){width=70%}

```c
enum { PTE_V = 1, PTE_R = 2, PTE_W = 4, PTE_X = 8,       // 页表项的标志位
       PTE_U = 16, PTE_G = 32, PTE_A = 64, PTE_D = 128 };  // 物理页号在第 31 到 10 位
```
:::

R、W、X 不全为 0 的表项是叶子，全为 0 的有效表项指向下一级页表。R 为 0 而 W 为 1 是保留的编码。

## 两级页表的遍历

::: {.并排 left=40%}
![](fig/walk.svg){width=100%}

```c
static int walk(uint32_t va, int acc, uint32_t *leaf) {
  uint64_t table = (uint64_t)BITS(satp, 21, 0) << 12;
  for (int level = 1; level >= 0; level--) {
    uint32_t pte, vpn = level ? BITS(va, 31, 22) : BITS(va, 21, 12);
    if (!read_pte(table + vpn * 4, acc, va, &pte)) return 0;
    if (!(pte & PTE_V) || (!(pte & PTE_R) && (pte & PTE_W))) break;
    if (pte & (PTE_R | PTE_W | PTE_X)) {
      if (level == 1) break;
      *leaf = pte;
      return 1;
    }
    table = (uint64_t)(pte >> 10) << 12;
  }
  trap(PAGE_FAULT[acc], va);
  return 0;
}
```
:::

遍历是一个两次迭代的循环，读到无效表项或者在第 0 级仍是指针，都触发缺页异常。第 0 级页表按需分配，页表因此比单级页表小得多。

## 页表项的权限位

<!-- 大纲 权限位与缺页异常 -->

::: 上下
![](fig/sv32-pte4.svg){width=70%}

```c
static int permitted(uint32_t pte, int acc) {
  int allowed = acc == ACC_X ? pte & PTE_X : acc == ACC_R ? pte & PTE_R : pte & PTE_W;
  if (!allowed) return 0;
  if (priv == PRIV_U && !(pte & PTE_U)) return 0;
  if (priv == PRIV_S && (pte & PTE_U) &&
      (acc == ACC_X || !(mstatus & MSTATUS_SUM))) return 0;
  if (!(pte & PTE_A) || (acc == ACC_W && !(pte & PTE_D))) return 0;
  return 1;
}
```
:::

叶子表项的权限位决定用户态和监管态能否读、写、执行这一页。权限不够时同样触发缺页异常，处理程序补好映射后可以重新执行出错的指令。

## TLB 缓存翻译的结果

<!-- 大纲 TLB 与大页 -->

::: {.并排 left=40%}
![](fig/tlb-hit.svg){width=100%}

```c
static int translate(uint32_t va, int acc, uint64_t *pa) {
  if (priv == PRIV_M || !(satp >> 31)) { *pa = va; return 1; }
  uint32_t asid = BITS(satp, 30, 22), vpn = va >> 12, pte;
  TlbEntry *e = 0;
  for (int i = 0; i < TLB_SIZE; i++)
    if (tlb[i].valid && tlb[i].asid == asid && tlb[i].vpn == vpn) e = &tlb[i];
  if (e) {
    tlb_hits++;
    pte = e->pte;
  } else {
    tlb_misses++;
    if (!walk(va, acc, &pte)) return 0;
  }
  if (!permitted(pte, acc)) { trap(PAGE_FAULT[acc], va); return 0; }
  if (!e) {
    tlb[tlb_victim] = (TlbEntry){ 1, asid, vpn, pte };
    tlb_victim = (tlb_victim + 1) % TLB_SIZE;
  }
  *pa = (uint64_t)(pte >> 10) << 12 | BITS(va, 11, 0);
  return 1;
}
```
:::

TLB 命中时不必读页表，权限检查仍然要做。工作集为 4 页时命中率是 99.35%，增加到 12 页超过 8 个表项以后降到 87.88%。

## TLB 缺失与一致性

::: {.并排 left=40%}
![](fig/tlb-miss.svg){width=100%}

```c
static void sfence_vma(uint32_t rs1, uint32_t rs2) {
  for (int i = 0; i < TLB_SIZE; i++)
    if ((rs1 == 0 || tlb[i].vpn == x[rs1] >> 12) && (rs2 == 0 || tlb[i].asid == x[rs2]))
      tlb[i].valid = 0;
}
```
:::

缺失时由页表遍历器读页表项并填充 TLB。TLB 不会自动跟踪页表的修改，要执行 sfence.vma；ASID 则让切换进程时不必清空 TLB。

## 4 MiB 大页

::: {.并排 left=40%}
![](fig/superpage.svg){width=100%}

```c
    if (pte & (PTE_R | PTE_W | PTE_X)) {
      if (level == 1 && BITS(pte, 19, 10) != 0) break;
      *leaf = pte;
      *leaf_level = level;
      return 1;
    }
```
:::

叶子出现在第一级页表时映射 4 MiB，页内偏移有 22 位，物理地址必须按 4 MiB 对齐。32 个数据页的访问从缺失 37 次降到整个区域只缺失 1 次。

## 缓存的虚实寻址

<!-- 大纲 缓存与翻译的开销 -->

![](fig/vipt.svg){width=52%}

虚拟索引、物理标记的缓存用页内偏移取组，同时让 TLB 翻译，用翻译出的物理页号比较标记。这要求每一路不超过一个页的大小。

## 翻译的开销

![](fig/cost.svg){width=80%}

TLB 缺失时多读的页表项随层数增加。页表遍历缓存、二级 TLB、大页和新型的翻译结构都是为了降低这笔开销。
