# 内存管理与堆分配器

## 本小节要回答的问题

- 指针背后的那块内存住在哪里？谁分配，谁收回？
- `malloc`/`free` 是怎么实现的？
    - 目标、约束、碎片
    - 隐式链表 → 显式链表 → 分离链表
    - 去脚部、小块、多线程
- 能不能不让程序员调用 `free`？
    - 垃圾回收、引用计数、所有权
- 目标：能独立完成 Malloc Lab 这类作业

## 本小节的范围

- 指针、数组、结构体：见「C 语言基础」
- 存储期、未定义行为、标准库整体：见「C 语义、标准库与运行时环境」
- Java、Go 等托管运行时：见「其他语言与虚拟机」
- `brk`/`mmap` 的内核实现、地址空间全貌、内核的伙伴系统与 slab：见第 4 章「内存分配与地址空间」
- 本小节站在**用户态分配器**的位置

## 程序内存布局与动态分配

## 变量住在哪里

| 区域 | 存放 | 生命周期 | 管理者 |
|---|---|---|---|
| text / rodata | 指令、字面量、`const` 全局量 | 整个运行期 | 装载器 |
| data / bss | 有初值 / 无初值的全局与 `static` 变量 | 整个运行期 | 装载器 |
| 堆 | `malloc` 得到的存储，向高地址长 | 显式申请、显式释放 | 分配器 |
| 栈 | 局部变量、返回地址，向低地址长 | 函数调用期间 | 编译器生成的代码 |

- 堆上只有**无名**存储；指向它的指针变量通常在栈上
- 声明 = 分配存储 + 起名字；`malloc` 只做前一件

## 打印地址看布局

```c
int counter = 1;               /* .data */
int table[1024];               /* .bss */
void probe(int depth) {
    static int calls;          /* .bss，只有一份 */
    int local;                 /* 本层栈帧 */
    int *dyn = malloc(sizeof *dyn);   /* dyn 在栈上，*dyn 在堆上 */
    printf("%d %p %p %p\n", depth, (void *)&calls,
           (void *)&local, (void *)dyn);
    if (depth < 3) probe(depth + 1);
    free(dyn);
}
```

- `&calls` 不变；`&local` 每层变小：栈向下长
- `dyn` 的先后关系**不受保证**；每次运行地址不同：ASLR

## 栈变量的生命周期

- 返回时只挪栈指针，内容不清除
- **指向栈帧的指针只在该函数返回前有效**
- 往下传：安全

```c
char buf[256];
load(buf, sizeof buf);     /* caller 的帧一直在 */
```

- 往上传：悬空引用

```c
char *make_name(void) {
    char name[32];
    snprintf(name, sizeof name, "user-%d", 42);
    return name;           /* 返回后帧已不存在 */
}
```

## 为什么悬空引用「有时能用」

- 刚返回时那块栈还没被覆盖，第一次读可能是对的
- 下一次函数调用（甚至 `printf` 本身）在同一位置建帧，内容被覆盖
- 多插一行打印就可能从「正确」变成乱码
- 编译器只抓最直白的情形（`-Wreturn-local-addr`）
- 三种正确写法 = 三种生命周期
    - 调用者提供缓冲区
    - 堆上分配，调用者 `free`
    - `static`：全程一份，后次覆盖前次，线程不安全

## 什么时候需要堆

- 大小运行时才知道：从文件读入的矩阵
- 生命周期跨越函数：链表节点

| 函数 | 要点 |
|---|---|
| `malloc(n)` | 不初始化 |
| `calloc(k, n)` | 清零，并检查 `k*n` 溢出 |
| `realloc(p, n)` | 可能搬家，旧指针一律作废 |
| `free(p)` | 只能释放分配函数返回的原始指针；`free(NULL)` 无操作 |
| `aligned_alloc(a, n)` | 指定对齐（C11） |

- x86-64 Linux：返回地址 16 字节对齐；`malloc(0)` 结果由实现决定

## 写法惯例

```c
struct node *p = malloc(sizeof *p);          /* 用 sizeof *p */
double *v = malloc(n * sizeof *v);
if (p == NULL || v == NULL) { /* 处理失败 */ }

double *tmp = realloc(v, 2 * n * sizeof *v); /* 先放临时变量 */
if (tmp == NULL) { /* v 仍有效，数据没丢 */ }
else v = tmp;
```

- `v = realloc(v, ...)` 失败时丢掉原块：泄漏
- `realloc(p, 0)`：各实现不一，C23 定为未定义行为；释放就用 `free`

## 谁来 free：所有权约定

- 每块堆内存在任一时刻有**唯一所有者**负责释放
- 所有权可转移，但要写进接口文档
    - 「返回的字符串由调用者释放」
    - 「库分配的库释放，客户分配的客户释放」
- 检验：任何路径上成功的 `malloc` 次数 = `free` 次数
    - 前者多：泄漏；后者多：重复释放

## 例：字符串队列（CMU C 实验）

```c
bool queue_insert_tail(queue_t *q, const char *s) {
    elem_t *e = malloc(sizeof *e);
    if (e == NULL) return false;
    size_t len = strlen(s) + 1;                  /* 含 '\0' */
    e->value = malloc(len);
    if (e->value == NULL) { free(e); return false; }  /* 撤销 */
    memcpy(e->value, s, len);
    e->next = NULL;
    if (q->tail) q->tail->next = e; else q->head = e;
    q->tail = e; q->size++;                      /* 冗余信息换 O(1) */
    return true;
}
```

- 释放链表：先取 `next` 再 `free`；先释放字符串再释放节点

## 堆从哪里来

- 内核只按页扩缩地址空间，不提供「给我 24 字节」
- 分配器一次要一大块，自己切小
- `brk`/`sbrk`：移动堆顶的 break；`sbrk(0)` 查询
- `mmap` 匿名映射：任意位置，按页取整
- glibc：主分配区用 `brk`；大请求（默认 ≥128 KiB，可动态上调）直接 `mmap`
- 推论
    - `free` 之后 `top` 里的占用不降：块回到了空闲链表
    - 写过界会「破坏堆」：元数据就在数据旁边

## 常见内存错误（一）

```c
scanf("%d", val);                      /* 坏指针：应为 &val */

int *y = malloc(n * sizeof *y);
for (...) y[i] += a[i][j] * x[j];      /* 读未初始化：malloc 不清零 */

int **rows = malloc(n * sizeof(int));  /* 大小写错 */
for (i = 0; i <= n; i++) rows[i] = 0;  /* 差一 */
char *c = malloc(strlen(s)); strcpy(c, s);   /* 少了 '\0' */
gets(buf);                             /* 不检查长度，C11 已删除 */
p += sizeof(int);                      /* 指针算术已按类型缩放 */
*size--;                               /* 应为 (*size)-- */
```

- 写坏的常是相邻块的元数据：崩溃发生在很久以后的 `malloc`/`free` 里

## 常见内存错误（二）

```c
free(x); y = malloc(64); free(x);   /* 重复释放：可能释放了 y */
free(x); ... y[i] = x[i]++;         /* 释放后使用 */
free(p + 1);  free(stack_array);    /* 释放了不该释放的 */

void handle(void) {
    int *tmp = malloc(n * sizeof *tmp);
    if (bad_input()) return;        /* 泄漏：这条路径忘了 free */
    free(tmp);
}
```

- 泄漏：只释放链表头；覆盖指针前没释放旧块
- 长期运行的程序：越来越慢，最终被拒绝或杀掉

## 找内存错误的工具

| 工具 | 原理 | 擅长 |
|---|---|---|
| gdb | 断点、硬件观察点 | 段错误现场；谁写坏了某地址 |
| Valgrind | 二进制翻译，慢数十倍 | 越界、未初始化、非法释放、泄漏 |
| ASan | 编译插桩 + 影子内存，约 2 倍 | 越界、释放后使用，带分配/释放栈 |
| `MALLOC_CHECK_=3` | glibc 自检 | 粗粒度发现重复释放 |
| 一致性检查器 | 自己写，遍历检查不变式 | 定位第一次坏掉的操作 |

- 自写分配器在一大块上切分时，Valgrind/ASan 看不到你的小块
- 工具用法：见「调试」小节

## 堆分配器基础与隐式空闲链表

## 显式分配器的约束

- 显式（`malloc`/`free`）vs 隐式（垃圾回收）
- 程序：任意顺序的 `malloc`/`free`，只要 `free` 的是已分配块
- 分配器
    - 不能控制块的数量和大小
    - 必须立即响应，不能缓冲或重排
    - 只能用空闲内存，元数据也在堆里
    - 必须对齐（x86-64：16 字节）
    - **不能移动已分配块**
- 为什么不能压缩？地址已交给程序，可能被复制到任何地方

## 两个目标

- 吞吐量：单位时间完成的请求数
- 聚合有效载荷 $P_k$：当前所有已分配块的有效载荷之和
- 堆大小 $H_k$：只增不减
- 峰值利用率 $U_k = \max_{i \le k} P_i / H_k$，理想为 1
- 开销 $O_k = H_k / \max_{i \le k} P_i - 1$，理想为 0
- 两者冲突：只分配不回收最快，利用率最差
- Malloc Lab：$P = w\,U + (1-w)\min(1, T/T_{libc})$，$w = 0.6$

## 碎片

| | 内部碎片 | 外部碎片 |
|---|---|---|
| 定义 | 块大小超出有效载荷的部分 | 总量够，没有单块够大 |
| 来源 | 头部脚部、对齐填充、策略 | 大小不同 + 生命周期不同 |
| 取决于 | 过去的请求，易测 | 将来的请求，难测 |

```text
p1 = malloc(32); p2 = malloc(40); p3 = malloc(48);
free(p2);           /* 中间留下一个洞 */
p4 = malloc(64);    /* 洞太小，只能扩堆 */
```

- CMU 某踪迹：内部碎片约 1.5%，加上外部碎片（最佳适配）共 8.3%

## 实现要回答的五个问题

1. `free(p)` 怎么知道块多大？→ 有效载荷前放**头部**
2. 怎么记录空闲块？
3. 选哪个空闲块？→ 放置策略
4. 多出来的部分？→ 分割
5. 释放的块怎么再用？→ 合并

| 方法 | 找空闲块的代价 |
|---|---|
| 隐式链表：按大小串起所有块 | 所有块数 |
| 显式链表：空闲块内存指针 | 空闲块数 |
| 分离链表：按大小类分多条 | 合适的类 |
| 平衡树：按大小排序 | 对数 |

## 块格式

- 字 = 8 字节，对齐 = 16 字节
- 块大小是 16 的倍数 → 低 4 位恒为 0 → 借最低位作已分配标志
    - 大小：`h & ~0xF`；标志：`h & 1`；写：大小按位或标志
- 头部在「16 的倍数 − 8」处，有效载荷紧随其后、16 对齐
- 隐式链表：当前地址 + 当前大小 = 下一块

```text
| 16/0 | 32/1 | 64/0 | 32/1 | 结尾 0/1 |
```

- 结尾块：大小 0、已分配，遍历到它停下

## 放置策略

- 首次适配：从头找第一个够大的；前部积累小碎片
- 下次适配：从上次停下处接着找；更快，碎片更重
- 最佳适配：找剩余最少的；利用率好，最慢，仍是贪心

| CMU 某踪迹总开销 | |
|---|---|
| 完美适配 | 1.6% |
| 最佳适配 | 8.3% |
| 首次适配 | 11.9% |
| 下次适配 | 21.6% |

## 最佳适配并不总赢

- 两个空闲块：20 与 15

| 请求 | 首次适配 | 最佳适配 |
|---|---|---|
| 10、20 | 10 进 20，20 失败 | 10 进 15，20 进 20，成功 |
| 8、12、12 | 8 进 20，12 进余下 12，12 进 15，成功 | 8 进 15，12 进 20，第二个 12 失败 |

- 最佳适配留下很小的碎片、保住大块；首次适配留下中等的洞
- Knuth：内存快用完时怎么都会用完，选简单快的
- 更好的出路：用数据结构让最佳适配变便宜

## 分割与合并

- 分割：剩余部分至少要是一个**最小块**，否则整块给出
- 只清标志位 → **假碎片**：相邻空闲块各自太小

```text
| 32/1 | 32/0 | 16/0 | ...   malloc(40)：相邻共 48，却找不到
```

- 合并：释放时把物理相邻的空闲块并起来
    - 立即合并：每次 `free` 都做，简单，可能来回分割合并
    - 延迟合并：找不到块时再统一做
- 和后块合并容易；和**前块**呢？不知道它从哪开始

## 边界标记

- 块末尾放头部的副本：**脚部**（Knuth）
- 从自己头部往前一个字 = 前块脚部 → 前块大小 → 前块头部
- 四种情形，都是常数时间（$m_1$、$m_2$ 为前后块大小）

| 情形 | 前块 | 后块 | 结果 |
|---|---|---|---|
| 1 | 已分配 | 已分配 | 只改本块标志，大小 $n$ |
| 2 | 已分配 | 空闲 | $n + m_2$ |
| 3 | 空闲 | 已分配 | $m_1 + n$，从前块开始 |
| 4 | 空闲 | 空闲 | $m_1 + n + m_2$ |

- 序言脚部、结尾块都标为已分配：边界不用特判

## 实现：类型与辅助函数

```c
typedef uint64_t word_t;
#define WSIZE 8
#define DSIZE 16
#define MIN_BLOCK 32
#define CHUNKSIZE 4096
typedef struct block {
    word_t header;               /* 大小 | 已分配位 */
    unsigned char payload[];     /* 灵活数组成员 */
} block_t;
static word_t pack(size_t size, bool alloc) { return size | alloc; }
static size_t get_size(block_t *b) { return b->header & ~(word_t)0xF; }
static bool get_alloc(block_t *b) { return b->header & 1; }
```

- 所有指针运算都封装进小函数：分配器错误的头号来源

## 实现：在块之间移动

```c
static block_t *payload_to_header(void *bp) {
    return (block_t *)((unsigned char *)bp - offsetof(block_t, payload)); }
static word_t *header_to_footer(block_t *b) {
    return (word_t *)(b->payload + get_size(b) - DSIZE); }
static block_t *find_next(block_t *b) {
    return (block_t *)((unsigned char *)b + get_size(b)); }
static word_t *find_prev_footer(block_t *b) { return &b->header - 1; }
static block_t *find_prev(block_t *b) {
    return (block_t *)((unsigned char *)b
                       - extract_size(*find_prev_footer(b))); }
static void write_block(block_t *b, size_t size, bool alloc) {
    b->header = pack(size, alloc);             /* 先写头部 */
    *header_to_footer(b) = pack(size, alloc); }
```

- 一律按 `unsigned char *` 做字节运算

## 实现：合并

```c
static block_t *coalesce(block_t *b) {
    block_t *next = find_next(b);
    bool prev_alloc = extract_alloc(*find_prev_footer(b));
    bool next_alloc = get_alloc(next);
    size_t size = get_size(b);
    if (prev_alloc && next_alloc) return b;               /* 1 */
    if (prev_alloc) { size += get_size(next);             /* 2 */
                      write_block(b, size, false); return b; }
    block_t *prev = find_prev(b);
    size += get_size(prev);                               /* 3 */
    if (!next_alloc) size += get_size(next);              /* 4 */
    write_block(prev, size, false);
    return prev;
}
```

## 实现：扩堆

```c
static block_t *extend_heap(size_t size) {
    size = round_up(size, DSIZE);
    void *bp = mem_sbrk((intptr_t)size);
    if (bp == (void *)-1) return NULL;
    block_t *b = payload_to_header(bp);   /* 旧结尾块变新头部 */
    write_block(b, size, false);
    find_next(b)->header = pack(0, true); /* 新结尾块 */
    return coalesce(b);                   /* 旧堆尾可能空闲 */
}
```

- `mem_sbrk`：Malloc Lab 模拟的 `sbrk`，失败返回 `(void *)-1`
- 新区域的头部恰好落在旧结尾块上，新结尾块落在最后一个字

## 实现：初始化

```c
int mm_init(void) {
    word_t *start = mem_sbrk(2 * WSIZE);
    if (start == (void *)-1) return -1;
    start[0] = pack(0, true);             /* 序言脚部 */
    start[1] = pack(0, true);             /* 结尾块 */
    heap_start = (block_t *)&start[1];
    return extend_heap(CHUNKSIZE) ? 0 : -1;
}
```

- 堆起点 16 对齐 → 结尾块在偏移 8 → 第一块有效载荷在偏移 16
- 序言、结尾都标为已分配：合并时不用特判边界

## 实现：查找与放置

```c
static block_t *find_fit(size_t asize) {      /* 首次适配 */
    for (block_t *b = heap_start; get_size(b) > 0; b = find_next(b))
        if (!get_alloc(b) && asize <= get_size(b)) return b;
    return NULL;
}
static void place(block_t *b, size_t asize) {
    size_t csize = get_size(b);
    if (csize - asize >= MIN_BLOCK) {         /* 分割 */
        write_block(b, asize, true);
        write_block(find_next(b), csize - asize, false);
    } else {
        write_block(b, csize, true);          /* 整块给出 */
    }
}
```

## 实现：malloc 与 free

```c
void *mm_malloc(size_t size) {
    if (size == 0 || size > SIZE_MAX - 2 * DSIZE) return NULL;
    size_t asize = round_up(size + DSIZE, DSIZE);   /* 头 + 脚 */
    block_t *b = find_fit(asize);
    if (!b) b = extend_heap(asize > CHUNKSIZE ? asize : CHUNKSIZE);
    if (!b) return NULL;
    place(b, asize);
    return b->payload;
}
void mm_free(void *bp) {
    if (bp == NULL) return;
    block_t *b = payload_to_header(bp);
    write_block(b, get_size(b), false);
    coalesce(b);
}
```

- `malloc(1..16)` → 32 字节；`malloc(17)` → 48 字节

## 实现：realloc

```c
void *mm_realloc(void *ptr, size_t size) {
    if (ptr == NULL) return mm_malloc(size);
    if (size == 0) { mm_free(ptr); return NULL; }
    block_t *b = payload_to_header(ptr);
    if (round_up(size + DSIZE, DSIZE) <= get_size(b))
        return ptr;                           /* 原地够用 */
    void *newp = mm_malloc(size);
    if (newp == NULL) return NULL;            /* 旧块不动 */
    memcpy(newp, ptr, get_size(b) - DSIZE);
    mm_free(ptr);
    return newp;
}
```

- 改进：后邻居空闲且够大就原地扩张，省一次复制

## 手工模拟

| 操作 | asize | 堆 |
|---|---|---|
| `mm_init()` | | `4096/0` |
| `p1 = malloc(24)` | 48 | `48/1 4048/0` |
| `p2 = malloc(100)` | 128 | `48/1 128/1 3920/0` |
| `p3 = malloc(8)` | 32 | `48/1 128/1 32/1 3888/0` |
| `free(p2)` | | `48/1 128/0 32/1 3888/0`（情形 1） |
| `p4 = malloc(40)` | 64 | `48/1 64/1 64/0 32/1 3888/0` |
| `free(p3)` | | `48/1 64/1 3984/0`（情形 4） |

- 隐式链表：`free` 常数时间，`malloc` 线性于**所有**块数
- Malloc Lab 起始代码就是它，只是 `coalesce` 留空

## 堆一致性检查器

- 分配器的错误：出错处与暴露处相隔很远
- 检查器：遍历整个堆，核对不变式；完好时静默

| 层次 | 不变式 |
|---|---|
| 块 | 16 对齐；大小合法；头脚一致；在堆界内 |
| 相邻 | 无相邻空闲块；无重叠、无缝隙 |
| 链表 | 都标为空闲；空闲块都在表里；`next`/`prev` 互逆；无环；类别正确 |
| 整体 | 序言、结尾完好；两种计数相等 |

- 只在操作边界调用：函数执行到一半时堆本来就不完整

## 检查器代码

```c
bool mm_checkheap(int line) {
    block_t *b = heap_start;
    CHECK(*find_prev_footer(b) == pack(0, true), "序言脚部被破坏");
    bool prev_free = false;
    for (; get_size(b) > 0; b = find_next(b)) {
        CHECK((uintptr_t)b->payload % DSIZE == 0, "未对齐");
        CHECK(get_size(b) >= MIN_BLOCK, "块大小非法");
        CHECK(b->header == *header_to_footer(b), "头脚不一致");
        CHECK(!(prev_free && !get_alloc(b)), "相邻空闲块未合并");
        prev_free = !get_alloc(b);
    }
    CHECK(get_alloc(b), "结尾块错误");
    return true;
}
```

- `CHECK` 失败时打印 `line` 与块地址；`#ifdef DEBUG` 开关

## 调试分配器

- 「有效载荷字节被改写」：分配器把元数据写进了别人的块
- 「有效载荷重叠」：同一段内存给了两个块
- 硬件观察点：`watch *0x8000000a0`，第一次停下处往往就是元凶
- 断言即契约：如在 `write_block` 里断言脚部落在块内
- 日志 + 脚本：检查有没有地址被同时分给两个块
- 判环：龟兔赛跑；或计数不超过空闲块总数
- CMU：检查器的质量单独计分

## 其他教学实现

- K&R（xv6 `umalloc.c`）
    - 只链空闲块，头部 = 大小 + next，按地址排成环
    - 下次适配，从尾端切；释放时插回并与相邻块合并
    - 64 位头部 16 字节：全是 16 字节请求时开销 50%
- 区域分配器：推指针分配，整块一次释放；快，碎片大
- Nand2Tetris Jack OS
    - 最简版：推指针，`deAlloc` 什么也不做
    - 完整版：空闲段链表，块前留长度字；不合并，整理留作扩展
- CS 162：先在 Pintos 里实现 `sbrk`，再写首次适配 + 分割 + 合并

## 高性能分配器设计

## 显式空闲链表

- 只把**空闲块**串起来，指针存在空闲块的有效载荷里

```text
已分配：| 头 | 有效载荷 ......... | 脚 |
空闲：  | 头 | next | prev | ... | 脚 |
```

- 逻辑相邻（链表）≠ 物理相邻（合并仍靠边界标记）
- 最小块：头 + 两指针 + 脚 = 32 字节
- 分配代价：线性于**空闲**块数；堆越满提速越明显

## 链表操作

```c
typedef struct links { struct block *next, *prev; } links_t;
static links_t *links(block_t *b) { return (links_t *)b->payload; }

static void list_insert(block_t *b) {          /* LIFO */
    block_t **head = &seg_heads[size_class(get_size(b))];
    links(b)->prev = NULL;
    links(b)->next = *head;
    if (*head) links(*head)->prev = b;
    *head = b;
}
static void list_remove(block_t *b) {
    block_t **head = &seg_heads[size_class(get_size(b))];
    block_t *p = links(b)->prev, *n = links(b)->next;
    if (p) links(p)->next = n; else *head = n;
    if (n) links(n)->prev = p;
}
```

- 按当前大小找表：**先摘下，再改大小，再插回**

## 插入策略与合并

| 策略 | 代价 | 碎片 |
|---|---|---|
| LIFO：插表头 | 常数 | 较多 |
| FIFO：插表尾 | 常数 | 较多 |
| 地址顺序 | 要搜索 | 较少 |

```c
if (!get_alloc(next)) { list_remove(next); size += get_size(next); }
if (!prev_alloc) { block_t *prev = find_prev(b);
                   list_remove(prev); size += get_size(prev); b = prev; }
write_block(b, size, false);
list_insert(b);              /* 按合并后的大小入表 */
```

- 两个 `if` 覆盖四种情形；`place` 先摘下、分割后把剩余部分入表

## 分离空闲链表

```c
static int size_class(size_t size) {
    static const size_t limit[NUM_CLASSES - 1] = {
        32, 48, 64, 80, 96, 128, 256, 512,
        1024, 2048, 4096, 8192, 16384, 32768 };
    for (int i = 0; i < NUM_CLASSES - 1; i++)
        if (size <= limit[i]) return i;
    return NUM_CLASSES - 1;                    /* 无上限 */
}
static block_t *find_fit(size_t asize) {
    for (int c = size_class(asize); c < NUM_CLASSES; c++)
        for (block_t *b = seg_heads[c]; b; b = links(b)->next)
            if (asize <= get_size(b)) return b;
    return NULL;
}
```

- 15 个表头 120 字节，在 CMU「可写全局数据 ≤ 128 字节」以内

## 分离链表为什么好

- 吞吐量：多数搜索一两条短链表就结束
- 利用率：**类内首次适配 ≈ 全堆最佳适配**
    - 极端：每个大小一类 = 最佳适配
- 更好的适配：找到后再往后看 10 到 20 个，取最贴合的
- 简单分离存储：每类专属页，块等大，不分割不合并
    - 常数时间，块内无需头部（地址 → 页 → 大小）
    - 代价：取整的内部碎片 + 类间不能互用
    - slab 与多线程分配器的骨架
- 平衡树：对数时间最佳适配，但复杂、最小块更大

## 伙伴系统

- 一切取 2 的幂；第 $k$ 阶块大小 $2^k$，每阶一条链表
- 分配：取整到 $2^k$；没有就从更高阶对半分，另一半挂下一阶
- 释放：伙伴空闲就合并，升一阶再看
- 伙伴地址：偏移按位异或 $2^k$

```c
static void *buddy_of(void *blk, int k) {
    uintptr_t off = (uintptr_t)blk - (uintptr_t)base;
    return (char *)base + (off ^ ((uintptr_t)MIN << k));
}
```

- 例：偏移 32 的 16 字节块 ↔ 48；合并后偏移 32 的 32 字节块 ↔ 0

## 伙伴系统的取舍

- 合并不需要搜索；外部碎片被即时合并控制
- 内部碎片最坏近一半：`malloc(17)` 占 32
- 元数据：每阶每块「已分配」「已分割」两个位
- MIT 6.828 实验：每对伙伴只存一位 = 两者空闲状态的异或
    - 分配或释放一块就翻转；释放时原位为 1 → 伙伴也空闲 → 合并
    - 管 128 MB 时省约 1 MB
- 主场：内核物理页分配（Linux `alloc_pages`，见第 4 章）
- 用户态：大块后备、需要可预测延迟的内存池

## slab 与对象缓存

- SunOS（Bonwick，1994）：初始化比分配还贵
- 按类型建缓存；slab = 一页或几页，切成等大对象
- 释放后保持「已构造」，复用时跳过初始化
- 接口与内核细节：见第 4 章「内存分配与地址空间」
- 用户态视角：简单分离存储 + 按类型分类 + 跳过构造
- 三种思路（CS61C 2004 期末并列比较）
    - K&R：通用空闲链表
    - 伙伴：2 的幂分割与合并
    - slab：同尺寸对象批量管理

## 提升利用率：路线

- 先插桩量一量
    - `find_fit` 平均看多少块？
    - 请求大小分布：多少 ≤ 8？多少 ≤ 16？
- CMU 建议的顺序
    1. 去掉已分配块的脚部
    2. 缩小最小块（32 → 16）
    3. 压缩头部（难，不鼓励）
- 其他旋钮：`CHUNKSIZE`、分类边界、插入与适配策略、原地 `realloc`
- 每做一步 git 提交一次，提交信息里记下利用率与吞吐量

## 去掉已分配块的脚部

- 脚部只在合并时用，且只有前块**空闲**时才需要它的大小
- 前块是否已分配：存进**本块**头部的第 1 位

```c
#define ALLOC      0x1
#define PREV_ALLOC 0x2
static void write_block(block_t *b, size_t size, bool alloc) {
    b->header = pack(size, alloc, get_prev_alloc(b));
    if (!alloc) *header_to_footer(b) = b->header;   /* 只有空闲块有脚部 */
    set_prev_alloc(find_next(b), alloc);           /* 同步后继块 */
}
```

- `coalesce` 改读本块的 `PREV_ALLOC`；扩堆时继承旧结尾块的这一位
- 已分配块：`asize = round_up(size + 8, 16)`，但不小于 32

## 去脚部的收益与误区

| 请求 | 有脚部 | 无脚部 |
|---|---|---|
| `malloc(24)` | 24+16=40 → 48 | 24+8=32 → 32 |
| `malloc(5)` | 32 | 仍是 32 |

- 去脚部**不能**减小最小块：空闲块仍需头、两指针、脚
- 头部低两位（前块位、本块位）
    - 情形 1 释放：本块 `11` → `10`，补写脚部；后块前块位清零
    - 合并块继承最前面那块的前块位

## 缩小最小块到 16 字节

- 16 字节块只能保留两个字段：头部 + 一个指针
- 一种设计
    - 16 字节空闲块挂单向链表，只存头部和 `next`
    - 头部再借一位：「前块是 16 字节小块」
    - 前块是小块 → 前块起点 = 本块头部往前 16 字节，无需脚部
- `malloc(1..8)` 只占 16 字节，省一半
- 代价：多一类特殊块，链表操作和合并都要分情况
- 压缩头部到 4 字节：要保证对齐、处理异构相邻块，收益有限

## 多线程：一把大锁

- `malloc`/`free` 是所有线程共享的数据结构
- 一把大锁：一定正确，但不可扩展
    - 多核频繁分配小对象时，一核干活，他核等锁
- 真实负载（南大《操作系统》）
    - 越小的对象分配越频繁
    - 大对象少，且分配后读写量与大小成正比，开销可摊薄
- 结论：只需让**小对象**快；瓶颈是**可扩展性**，不是算法

## 快路径与慢路径

- 快路径：覆盖绝大多数情况，线程本地，不碰锁
    - 每线程每大小类一组 slab，分配 = 取表头，释放 = 挂回
- 慢路径：本地空了 → 加锁从全局批量取；本地太多 → 批量还
- 大对象：全局的伙伴系统或直接 `mmap`，加锁无妨
- 新问题
    - 跨线程释放：A 分配、B 释放，放进「远程释放」链表
    - 膨胀（blowup）：Hoard（ASPLOS 2000），空闲超阈值交还全局
    - 伪共享：每线程专属页
    - 元数据从哪来：分配器不能调用自己

## 工业分配器

| 分配器 | 要点 |
|---|---|
| ptmalloc2（glibc） | 多分配区（64 位默认 ≤ 8 × 核数）；2.26 起每线程 tcache，每类 ≤ 7 块；大块 `mmap` |
| tcmalloc | 线程（新版每 CPU，借助 rseq）缓存 + 中心空闲链表 + 页堆 |
| jemalloc | 多分配区轮流绑定；线程缓存；每翻一倍 4 档，内部碎片约 ≤ 20% |
| mimalloc | 空闲链表分片：每页自带空闲链表；本线程释放与远程释放分开，后者原子压入 |

## 南大 M5：并行内存分配器

- 独立环境：无 libc、无 pthreads；只有 `vmalloc`/`vmfree`（包装 `mmap`）和自旋锁
- 规约：堆 = 不相交区间集合 $H$
    - `mymalloc(s)`：返回与 $H$ 中区间都不相交的 $[\ell, \ell+s)$ 的左端点，加入 $H$
    - `myfree(l)`：删去左端点为 $l$ 的区间；否则未定义行为
- 8 字节对齐；占用超过申请量 4 倍判错；内存充足时不能频繁失败
- 路线：先一把大锁做对，再把小对象挪到线程本地快路径
- 内核版：第 4 章 `kalloc` 实验；锁：第 5 章「互斥与锁」

## 调试并发分配器

- 错误只在特定交错下出现；日志会改变时序（探针效应）
- 同一份代码既编进实验环境，也编进普通线程库的测试程序
- 分层测试
    - 单线程冒烟 → 只分配的并发 → 专测释放 → 长时间压力
- 每次分配、释放打日志，脚本检查重复分配
- **脱离负载谈优化没有意义**
    - Wilson 等 1995 综述：先理解真实程序的分配行为

## 垃圾回收与所有权

## 为什么要自动回收

- `malloc` 的义务：每条路径上分配与释放恰好配对，释放后不再用
- 大程序几乎无法证明 → 泄漏、释放后使用、重复释放的漏洞
- 隐式分配器 = 垃圾回收器

```c
void foo(void) {
    int *p = malloc(128);
    return;          /* p 消失，这 128 字节再也无法访问 */
}
```

- Lisp、Java、Python、Go、JavaScript：无裸指针，无释放接口

## 可达性：内存是一张图

- 节点 = 堆块，边 = 指针
- 根：寄存器、栈上局部变量、全局变量
- 从根出发可达 = 活；不可达 = 垃圾
- 前提
    - 能区分指针和非指针
    - 指针指向块的开头
    - 不把指针藏起来（转成整数再转回）
- 托管语言保证这些前提，C 一个都不保证

## 四族经典算法

| 算法 | 提出 | 移动对象 |
|---|---|---|
| 标记清除 | McCarthy，1960 | 否（另做压缩则会） |
| 引用计数 | Collins，1960 | 否 |
| 复制 | Minsky，1963 | 是 |
| 分代 | Lieberman 与 Hewitt，1983 | 通常是 |

## 标记清除：标记

- 空间不够时启动；头部低位里留一个标记位

```c
void mark(word_t p) {
    block_t *b = block_containing(p);       /* 不指向块则 NULL */
    if (b == NULL || is_marked(b)) return;
    set_mark(b);
    word_t *w = (word_t *)b->payload;
    for (size_t i = 0; i < (get_size(b) - DSIZE) / WSIZE; i++)
        mark(w[i]);                         /* 每个字都可能是指针 */
}
```

- 从每个根调用 `mark`，再 `sweep`
- 实际用显式标记栈或指针反转，避免递归撑爆栈

## 标记清除：清除

```c
void sweep(void) {
    for (block_t *b = heap_start; get_size(b) > 0; b = find_next(b)) {
        if (is_marked(b)) {
            clear_mark(b);                  /* 留给下一轮 */
        } else if (get_alloc(b)) {
            write_block(b, get_size(b), false);
            b = coalesce(b);                /* 从合并结果继续 */
        }
    }
}
```

- 合并可能吞掉前块或后块，从合并结果往后跳正好越过整个区域

## C 的保守回收

- 把每个字都当作**可能的**指针：值落在某已分配块内就算可达
- Boehm–Demers–Weiser：替换 `malloc`，`free` 什么也不做
- 局限
    - 长得像地址的整数会留住垃圾：不保证回收全部
    - 指针可指向块中间：用按起始地址排序的平衡树找块
    - 不能移动对象 → 越来越碎
- 停顿：回收时对象图不能变 → 停下整个程序
- 经验数字（CS 162 2005）：回收常占 20% 以上处理器时间

## 移动式、分代与并发

- 复制式：两个半空间，存活对象复制过去并紧凑排列
    - 工作量 ∝ 存活对象；无碎片；浪费一半空间（Cheney 1970）
- 标记压缩：存活对象滑向一端
- 分代：弱分代假说——多数对象很快死去
    - 新生代频繁复制回收；存活者晋升老年代
    - 写屏障记录「老指向新」的指针
- 增量与并发：三色标记 + 写屏障
    - Java G1、ZGC；Go 并发标记清除（不移动）
    - 停顿变短，但几十毫秒对某些应用仍是问题

## 引用计数

- 复制指针 +1，覆盖或离开作用域 −1，归零立即回收（可能级联）
- 及时、可预测；也适合管理文件、锁等资源
    - Unix 文件描述符、硬链接数
- CS61C 项目 4：矩阵切片共享数据

```c
void deallocate_matrix(matrix *mat) {
    if (mat == NULL) return;
    if (mat->parent == NULL) {              /* 原矩阵拥有 data */
        if (--mat->ref_cnt == 0) { free(mat->data); free(mat); }
    } else {                                /* 切片 */
        deallocate_matrix(mat->parent);
        free(mat);
    }
}
```

## 引用计数的弱点

- **环**回收不了：互相引用，计数永不归零
    - 双向链表、父指针、观察者模式
    - 弱引用不增加计数
    - CPython：引用计数为主 + 分代环检测（`gc` 模块，2.0 起）
- 每次指针赋值更新计数；多线程下要原子操作
- 级联释放大结构时同样会停顿

## 所有权与 RAII

- C++ RAII：资源绑定到对象生命周期，析构必定执行
    - `unique_ptr` 独占、只能移动；`shared_ptr` 原子计数；`weak_ptr` 破环
    - 只是提供工具，裸指针照样能悬空
- Rust：所有权是语言规则，编译器强制
    - 每个值唯一所有者，离开作用域即 `drop`
    - 赋值、传参默认**移动**，旧变量作废 → 不可能重复释放
    - 借用：多个 `&T` 或一个 `&mut T`，不可并存
    - 引用的生命周期不能超过所指的值

## Rust 拒绝悬空引用

```rust
fn make_name() -> &String {        // 编译错误
    let name = String::from("user-42");
    &name                          // name 在此释放，引用会悬空
}

fn make_name_ok() -> String {      // 正确：交出所有权
    String::from("user-42")
}
```

- C 版能编译，偶尔还「正确」；Rust 版编译不过
- 共享所有权：`Rc<T>` / `Arc<T>`，环要用 `Weak<T>`
- 代价转给程序员：双向链表、图要换写法

## 四种方案的比较

| | 手工 | 引用计数 | 追踪式 | 所有权 |
|---|---|---|---|---|
| 谁决定释放 | 程序员 | 计数归零 | 回收周期 | 编译器 |
| 释放后使用 | 可能 | 不会 | 不会 | 编译期排除 |
| 泄漏 | 可能 | 环 | 可达但不用的 | `Rc` 环 |
| 运行时开销 | 最小 | 每次赋值 | 周期回收 + 空间余量 | 同手工 |
| 停顿 | 无 | 级联时 | 有 | 无 |
| 释放时机 | 确定 | 确定 | 不确定 | 确定 |

- 机制与策略分离：极简接口把最难的策略推给了调用者
- 底层都还是一台分配器

## 小结

- 布局：静态区、栈、堆三种生命周期；指向栈帧的指针不能往上传
- 分配器：吞吐量与峰值利用率；内部碎片与外部碎片
- 隐式链表 + 边界标记：四种合并情形；检查器先行
- 显式 / 分离链表：类内首次适配 ≈ 最佳适配
- 利用率：去脚部、16 字节小块、原地 `realloc`
- 多线程：快慢路径分离，线程本地 slab
- 自动管理：标记清除、引用计数、所有权，各有代价
