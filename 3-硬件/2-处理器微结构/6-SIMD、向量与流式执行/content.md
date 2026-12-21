# SIMD、向量与流式执行

前面几个小节让指令流过流水线，并设法让一个周期里完成的指令尽可能多。本小节换一个角度。很多程序要对成千上万个数据做完全相同的运算，这时没有必要对每个数据都取一次指令、译一次码。让一条指令同时作用于一批数据，取指、译码和控制的开销就被这一批数据分摊了，执行单元也可以排得密密麻麻。本小节从一个最普通的标量循环出发，依次改写成打包 SIMD、向量处理器和脉动阵列，每一步只加入一样东西，并用 C 写的模拟器把它做成可运行、可测试的程序。它们是同一条演进线索上的几个站点，最后一站正是第 7 章里 AI 加速器和张量核的核心结构。

本小节讲的是微结构，也就是这些机器的内部怎样组织，一条指令怎样变成许多个元素的运算。向量化编译器和 SIMD 程序的优化技巧不是重点，GPU 的线程模型见第 7 章“AI 加速器”一节的 7.1.2。

## 数据级并行与标量循环

本小节反复使用的例子是 saxpy，即 single-precision a times x plus y。它对两个数组逐元素计算 y[i] = a × x[i] + y[i]，是线性代数库里最基本的运算之一。写成标量循环如下。

```c
void saxpy(int n, float a, const float *x, float *y) {
  for (int i = 0; i < n; i++)
    y[i] = a * x[i] + y[i];          // 每次迭代处理一个元素
}
```

每次迭代读两个数，做一次乘加，写回一个数，各次迭代之间没有任何依赖。这种对许多数据做同样的事、而且互不相干的性质，叫作数据级并行（data-level parallelism，DLP）。按照弗林分类法（Flynn's taxonomy），一条指令流作用于多个数据流的机器属于 SIMD（single instruction, multiple data）。

![标量执行一次只处理一个元素，八个元素需要八个周期。](fig/scalar.svg){width=60%}

标量处理器每个周期最多处理一个元素。即便它是超标量的，要同时处理多个元素，也得为每个元素取、译并发射一条指令，前端很快成为瓶颈。本小节的所有程序都放在 `code/` 目录下，`s0.c` 是上面的标量版本，其余各步都以它为基准。`test.py` 检查每个程序的输出，saxpy 的各种写法都应得到 y[i] = 2i + 1。

## 打包 SIMD

最直接的办法是把几个元素打包进同一个寄存器，用一条指令同时运算。x86 的 SSE 有 128 位的 XMM 寄存器，ARM 的 NEON 也是 128 位，一个寄存器装得下 4 个 32 位的 float。寄存器按 32 位切开，每一段叫作一个分道（lane）。SSE 的 `mulps`、`addps` 和 NEON 的向量形式 `fmul`、`fadd` 让四个分道各自做一次同样的运算，分道之间互不相通。

![128 位寄存器分成四个分道，一条指令让四个分道各做一次乘加。](fig/simd.svg){width=50%}

直接写 SSE 或 NEON 的内建函数会把代码绑定在某种指令集上。GCC 和 Clang 提供了向量扩展，`__attribute__((vector_size(16)))` 声明一个 16 字节的向量类型，编译器把加、乘等运算翻译成目标机器上对应的 SIMD 指令，在 x86 上是 SSE，在 ARM 上是 NEON。这样程序既可移植，又能在任何机器上运行测试。

```c
typedef float v4sf __attribute__((vector_size(16)));   // 128 位，装下 4 个 float

static inline v4sf vload(const float *p) { v4sf v; memcpy(&v, p, sizeof v); return v; }
static inline void vstore(float *p, v4sf v) { memcpy(p, &v, sizeof v); }

// 只适用于 n 是 4 的倍数的情形
void saxpy(int n, float a, const float *x, float *y) {
  v4sf va = {a, a, a, a};            // 把标量 a 复制到四个分道
  for (int i = 0; i < n; i += 4)
    vstore(y + i, va * vload(x + i) + vload(y + i));   // 一次处理四个元素
}
```

`vload` 和 `vstore` 用 `memcpy` 在内存与向量之间搬运 16 个字节，编译器会把它们识别成一条（可能未对齐的）向量装入或存储指令。循环每次前进 4 个元素，循环体只有两次装入、一次乘、一次加和一次存储，指令数是标量版本的四分之一。`s1.c` 的函数有一个前提，注释里写得很明白，元素个数必须是 4 的倍数。

## SIMD 的宽度写死在指令里

现实里的 n 并不总是 4 的倍数，于是要补一个尾部循环，处理主循环之后剩下的不足 4 个的元素。

![n 为 10 时，两组向量运算处理前八个元素，尾部循环逐个处理最后两个。](fig/tail.svg){width=52%}

```c
void saxpy(int n, float a, const float *x, float *y) {
  v4sf va = {a, a, a, a};
  int i = 0;
  for (; i + 4 <= n; i += 4)         // 主循环：每次四个元素
    vstore(y + i, va * vload(x + i) + vload(y + i));
  for (; i < n; i++)                 // 尾部循环：处理不足四个的剩余元素
    y[i] = a * x[i] + y[i];
}
```

尾部循环是一段额外的标量代码，它使程序变长，也使最后几个元素以低效的方式处理。更深的问题是宽度本身。代码里的 4 来自 128 位的寄存器。x86 后来出现了 256 位的 AVX 和 512 位的 AVX-512，每加宽一次，指令集里就多一整套新指令，程序必须针对每个宽度重写、重新编译，旧程序在新机器上不能自动享受更宽的寄存器。SIMD 的宽度被写死在了指令编码里。

## 向量长度寄存器

向量处理器的办法是把宽度从指令里拿走，放进一个状态里。向量机器有一个向量长度寄存器 vl，向量指令处理寄存器的前 vl 个元素。程序不假定一个寄存器能装多少个元素，而是每一轮告诉硬件还剩 avl 个元素要处理，硬件回答这一轮实际处理 vl 个，vl 不超过它自己的最大长度 VLMAX。RISC-V 的向量扩展（RVV）用 `vsetvli` 指令完成这件事，本小节的模拟器里就叫 `vsetvl`。

```c
// 一台简化的向量机器：向量寄存器、向量长度寄存器，以及少数几条向量指令。
#include <stdio.h>

#define VLMAX 8                      // 一个向量寄存器最多装 8 个元素
#define NVREG 8                      // 向量寄存器 v0 到 v7

static float v[NVREG][VLMAX];        // 向量寄存器堆
static int vl;                       // 向量长度寄存器：当前指令处理前 vl 个元素
static int vl_log[64], nlog;         // 记录每次 vsetvl 的结果，仅用于观察

// 请求处理 avl 个元素，硬件给出本轮实际处理的个数 min(avl, VLMAX)。
static inline int vsetvl(int avl) {
  vl = avl < VLMAX ? avl : VLMAX;
  vl_log[nlog++] = vl;
  return vl;
}

static inline void vle(int vd, const float *p) {            // 向量装入
  for (int i = 0; i < vl; i++) v[vd][i] = p[i];
}
static inline void vse(int vs, float *p) {                  // 向量存储
  for (int i = 0; i < vl; i++) p[i] = v[vs][i];
}
static inline void vfmul_vf(int vd, int vs, float f) {      // vd = vs * f
  for (int i = 0; i < vl; i++) v[vd][i] = v[vs][i] * f;
}
static inline void vfadd_vv(int vd, int vs1, int vs2) {     // vd = vs1 + vs2
  for (int i = 0; i < vl; i++) v[vd][i] = v[vs1][i] + v[vs2][i];
}
static inline void vfmacc_vf(int vd, float f, int vs) {     // vd = vd + f * vs
  for (int i = 0; i < vl; i++) v[vd][i] += f * v[vs][i];
}
```

这台机器与 RISC-V V 扩展的语义大体一致，但做了几处简化。真实的 `vsetvli` 还要设置元素宽度（SEW）和寄存器分组系数（LMUL），这里元素固定为 32 位浮点数，不分组。真实的 VLMAX 等于 VLEN 乘以 LMUL 再除以 SEW，由实现决定，程序看不见，这里把它固定为 8。当 avl 介于 VLMAX 和 2 倍 VLMAX 之间时，规范允许硬件给出小于 VLMAX 的值，这里一律取 min(avl, VLMAX)，也就是规范允许的最大值。真实的 `vfmacc.vf` 从标量浮点寄存器取乘数，这里直接用 C 的参数。向量寄存器就是 C 数组 `v`，`vl_log` 只用来在测试里观察每一轮的 vl。

有了 `vsetvl`，saxpy 改写成一个按块推进的循环，这种写法叫作 strip-mining（条带挖掘）。

```c
void saxpy(int n, float a, const float *x, float *y) {
  while (n > 0) {
    int k = vsetvl(n);               // 本轮处理 k 个元素，k 不超过 VLMAX
    vle(0, x);                       // v0 = x[0..k-1]
    vle(1, y);                       // v1 = y[0..k-1]
    vfmacc_vf(1, a, 0);              // v1 = v1 + a * v0
    vse(1, y);
    x += k; y += k; n -= k;          // 指针前进，剩余元素减少
  }
}
```

每一轮先问硬件本轮处理几个元素，然后装入、乘加、存回，指针前进 k 个元素，剩余个数减去 k。n 为 21、VLMAX 为 8 时，三轮的 vl 依次是 8、8、5，最后一轮自然短一些，不需要单独的尾部循环。如果换一台 VLMAX 为 16 的机器，同一段代码不用改动，也不用重新编译，只会循环得更少。这是向量指令集和 SIMD 指令集在软件层面最大的区别。

![每一轮由 vsetvl 决定处理的元素个数，最后一轮自然变短。](fig/vsetvl.svg){width=60%}

## 车道与多车道执行

向量寄存器可以很长，Cray-1 在 1976 年就有 64 个元素的向量寄存器。执行单元却不必同样宽，硬件可以把元素分摊到几个并行的车道（lane）上，每个车道有自己的一份寄存器堆切片和各自的功能单元。元素按车道数交错存放，元素 i 属于车道 i 除以车道数的余数。有 L 个车道的机器每个周期处理 L 个元素，一条 vl 个元素的向量指令要占用功能单元 ⌈vl / L⌉ 个周期。本小节把每个周期处理的一批元素叫作一组。

![两个车道的向量单元，偶数元素在车道 0，奇数元素在车道 1。](fig/lanes.svg){width=55%}

车道数是微结构的选择，不属于指令集。同一个向量程序可以运行在 2 车道的小核上，也可以运行在 16 车道的大核上，这和前面的 VLMAX 一样，是在程序之外做的决定。各车道只处理自己那一份元素，车道之间几乎没有连线，所以增加车道只需要把同样的结构复制几份，这是向量处理器容易扩展的原因。开源的 Ara 向量处理器正是这样组织的，每个车道里有自己的浮点单元和一份向量寄存器堆。

## 链接执行

一条向量指令要占用功能单元很多个周期，而下一条指令往往要用它的结果。例如 saxpy 里乘法的结果送给加法，加法的结果送给存储。如果下一条指令必须等上一条把所有元素都算完才开始，各条指令就一条接一条串行执行，大量功能单元闲着。链接（chaining）允许后一条指令在前一条产生出第一组结果之后立刻开始，一边接收前一条陆续送来的结果，一边处理，像流水线上的工序首尾相接。

为了看到效果，`vm2.h` 在模拟器上加入一个简单的周期模型。三个功能单元，也就是访存、乘法和加法各有一个，每条指令的流水线延迟分别是 4、3、3 个周期，存储的延迟是 1 个周期。指令按程序顺序发射，一条指令在它的功能单元空闲、并且它读的寄存器已就绪时开始。区别在于就绪的含义，不链接时是源寄存器的全部元素都已写好，链接时只要第一组元素已经写好。

```c
// 在向量机器上加入周期模型：多车道，以及可选的链接执行。
#include "vm1.h"

enum { MEM, MUL, ADD, NUNIT };       // 三个功能单元：访存、乘法、加法

static int lanes = 2;                // 车道数，每个周期每个功能单元处理 lanes 个元素
static int chaining = 1;             // 非零表示允许链接
static int unit_free[NUNIT];         // 各功能单元下一次空闲的周期
static int first[NVREG], whole[NVREG];   // 寄存器的第一组元素、全部元素就绪的周期
static int prev_start, finish;       // 上一条指令的开始周期，以及全部指令完成的周期

// 发射一条指令：它在 unit 上执行，流水线延迟为 lat，写 vd，读 vs1 和 vs2（-1 表示没有）。
static inline void issue(int unit, int lat, int vd, int vs1, int vs2) {
  int groups = (vl + lanes - 1) / lanes;           // 元素分成的组数，每组占一个周期
  int s = unit_free[unit] > prev_start ? unit_free[unit] : prev_start;
  int src[2] = {vs1, vs2};
  for (int k = 0; k < 2; k++) {
    if (src[k] < 0) continue;
    int ready = chaining ? first[src[k]] : whole[src[k]];
    if (ready > s) s = ready;
  }
  unit_free[unit] = s + groups;
  prev_start = s;
  if (vd >= 0) { first[vd] = s + lat; whole[vd] = s + lat + groups; }
  if (s + lat + groups > finish) finish = s + lat + groups;
}

static inline void tvle(int vd, const float *p) { vle(vd, p); issue(MEM, 4, vd, -1, -1); }
static inline void tvse(int vs, float *p) { vse(vs, p); issue(MEM, 1, -1, vs, -1); }
static inline void tvfmul_vf(int vd, int vs, float f) { vfmul_vf(vd, vs, f); issue(MUL, 3, vd, vs, -1); }
static inline void tvfadd_vv(int vd, int a, int b) { vfadd_vv(vd, a, b); issue(ADD, 3, vd, a, b); }
```

这个模型有意做得很粗。它只有一个访存单元，也不处理寄存器的写后读冲突，所以后面的测试程序给每条指令使用互不相同的目标寄存器。用它来运行 saxpy 时，乘加拆成乘和加两条指令，才能看到两个功能单元的衔接。

```c
void saxpy(int n, float a, const float *x, float *y) {
  vsetvl(n);
  tvle(0, x);                        // v0 = x
  tvle(1, y);                        // v1 = y
  tvfmul_vf(2, 0, a);                // v2 = a * v0
  tvfadd_vv(3, 2, 1);                // v3 = v2 + v1
  tvse(3, y);
}
```

取 vl 为 8，两个车道，每条指令占 4 组。不链接时，两条 `vle` 共用访存单元先后开始，乘法在 x 全部装入之后的第 8 个周期开始，加法在乘法全部结束的第 15 个周期开始，存储在第 22 个周期开始，第 27 个周期全部完成。链接时，乘法在第 4 个周期就开始了，加法等 y 的第一组元素到达，在第 8 个周期开始，存储在第 11 个周期开始，第 16 个周期结束。

![有无链接的时空图。横轴是周期，浅灰部分是流水线延迟，深色部分是逐组产生结果的阶段。](fig/chain.svg){width=88%}

设元素分成 G 组。不链接时，各条指令一条接一条，总周期数是 4G + 11。链接时，两条 `vle` 受访存单元限制只能先后进行，加法最早在 max(G + 4, 7) 个周期开始，存储要等加法的第一组结果，还要等访存单元做完第二条 `vle`，总周期数是 max(add + 3, 2G) + 1 + G，其中 add 是加法开始的周期。`test.py` 对 1、2、4、8 个车道分别检查模拟器报告的周期数与这些公式相符，结果如下表。

| 车道数 | 每条指令占的组数 G | 不链接 | 链接 |
|---|---|---|---|
| 1 | 8 | 43 | 25 |
| 2 | 4 | 27 | 16 |
| 4 | 2 | 19 | 13 |
| 8 | 1 | 15 | 12 |

车道越多，每条指令占用功能单元的时间越短，固定的流水线延迟所占的比例越大，链接节省的周期数也越少。8 个车道时一条指令只占一个周期，链接只比不链接少 3 个周期。所以车道和链接是两种互补的手段，一个让每条指令更窄更快，一个让前后指令重叠起来。

## 掩码与收集、分散

真实的循环常常带有条件，例如只对正数做乘加，即 x[i] 大于 0 时 y[i] 加上 a × x[i]。向量机器没有办法对每个元素分别跳转，办法是用一个掩码（mask）寄存器标记哪些元素参与运算，先做比较得到每个元素一位的掩码，再让后续指令只更新掩码为 1 的元素。RVV 用 `v0` 寄存器的每一位保存掩码，被屏蔽的元素可以保持不变，也可以由硬件写成全 1。这里简化为一个单独的掩码数组，每个元素一个字节，被屏蔽的元素一律保持不变。

```c
// 在向量机器上加入掩码和索引访存。
#include "vm1.h"

static int vi[NVREG][VLMAX];         // 整数向量寄存器，装索引
static unsigned char vmask[VLMAX];   // 掩码寄存器，每个元素一个字节，非零表示参与运算

static inline void vle_i(int vd, const int *p) {            // 装入整数向量
  for (int i = 0; i < vl; i++) vi[vd][i] = p[i];
}
static inline void vmfgt_vf(int vs, float f) {              // vmask[i] = (vs[i] > f)
  for (int i = 0; i < vl; i++) vmask[i] = v[vs][i] > f;
}
static inline void vfmacc_vf_m(int vd, float f, int vs) {   // 带掩码：只更新掩码为 1 的元素
  for (int i = 0; i < vl; i++)
    if (vmask[i]) v[vd][i] += f * v[vs][i];
}
static inline void vluxei(int vd, const float *base, int vidx) {   // 收集：vd[i] = base[索引[i]]
  for (int i = 0; i < vl; i++) v[vd][i] = base[vi[vidx][i]];
}
static inline void vsuxei(int vs, float *base, int vidx) {         // 分散：base[索引[i]] = vs[i]
  for (int i = 0; i < vl; i++) base[vi[vidx][i]] = v[vs][i];
}
```

条件循环于是变成没有分支的向量循环。

```c
void saxpy_pos(int n, float a, const float *x, float *y) {
  while (n > 0) {
    int k = vsetvl(n);
    vle(0, x);
    vle(1, y);
    vmfgt_vf(0, 0.0f);               // 掩码：x[i] > 0 的位置为 1
    vfmacc_vf_m(1, a, 0);            // 只有掩码为 1 的元素被更新
    vse(1, y);
    x += k; y += k; n -= k;
  }
}
```

另一种常见的情形是数据在内存里不是连续排列的。向量装入指令默认读连续的地址。步长访存（strided access）读相隔固定间隔的地址，适合取出矩阵的一列。索引访存（indexed access）则由一个索引向量逐个给出各元素的地址。从内存里按索引取数叫作收集（gather），按索引存数叫作分散（scatter）。它们让稀疏矩阵、查表一类的程序也能向量化。RVV 的索引是以字节计的偏移，这里为简单起见使用元素下标。

![连续访存、步长访存和索引访存读取的元素。](fig/stride.svg){width=55%}

![掩码使被屏蔽的元素保持原值，收集按索引向量从内存中取数。](fig/mask.svg){width=42%}

```c
// 收集：y[i] += a * x[idx[i]]，x 的访问顺序由 idx 决定。
void gather_saxpy(int n, float a, const float *x, const int *idx, float *y) {
  while (n > 0) {
    int k = vsetvl(n);
    vle_i(0, idx);                   // 整数向量寄存器 vi0 装入索引
    vluxei(0, x, 0);                 // v0[i] = x[vi0[i]]
    vle(1, y);
    vfmacc_vf(1, a, 0);
    vse(1, y);
    idx += k; y += k; n -= k;
  }
}

// 分散：out[idx[i]] = y[i]，把 y 按 idx 给出的位置重新排列。
void scatter(int n, const float *y, const int *idx, float *out) {
  while (n > 0) {
    int k = vsetvl(n);
    vle_i(0, idx);
    vle(1, y);
    vsuxei(1, out, 0);               // out[vi0[i]] = v1[i]
    idx += k; y += k; n -= k;
  }
}
```

索引访存的代价很高。连续访存可以一次读出一整块缓存行，而收集的每个元素都可能落在不同的缓存行上，需要多次访问存储器。这是向量机器的存储系统最难设计的部分，也是向量处理器通常配备很宽的存储带宽和多个存储体的原因。

## 矩阵乘法中的数据复用

下面转向矩阵乘法，它是线性代数、图形和神经网络的核心运算。两个 N × N 的矩阵相乘，C[i][j] 是 A 的第 i 行和 B 的第 j 列的点积。

```c
void matmul(void) {
  for (int i = 0; i < N; i++)
    for (int j = 0; j < N; j++) {
      int s = 0;
      for (int k = 0; k < N; k++) {
        s += A[i][k] * B[k][j];
        use_a[i][k]++;               // A[i][k] 参与了 C[i][j] 的计算
        use_b[k][j]++;
      }
      C[i][j] = s;
    }
}
```

`use_a` 和 `use_b` 统计每个元素被读取的次数。N 为 4 时，A 和 B 的每个元素都恰好被使用 4 次，共读取 128 次，而不同的数据只有 32 个。一般地，三重循环做 N³ 次乘加，要读 2N³ 个操作数，输入矩阵却只有 2N² 个元素，每个元素平均被使用 N 次。这种重复使用叫作数据复用（data reuse）。

![计算 C 的第 1 行第 2 列的元素需要 A 的第 1 行和 B 的第 2 列，每个元素还要参与另外三个结果的计算。](fig/reuse.svg){width=62%}

复用说明对存储器的读取可以大幅压缩，只要一个元素被取出来之后，能就近喂给所有需要它的乘加器，就不必每次都回存储器去取。缓存用硬件自动保存近期数据来利用复用，见“存储层次”一节。向量寄存器靠软件显式地保存数据。脉动阵列则把复用写进了数据的流动路线里。

## 脉动阵列

脉动阵列（systolic array）由 H. T. Kung 和 Charles Leiserson 在 1978 年前后提出。名字来自心脏的收缩，数据像血液一样有节奏地在相邻的处理单元之间流动。阵列由规则排列的处理单元（processing element，PE）组成，每个 PE 只和上下左右的邻居相连，每个周期做一次乘加，同时把收到的数据传给下一个邻居。数据只在阵列边缘从存储器进入一次，之后一路在 PE 之间传递，PE 之间没有长连线，也没有全局的寄存器堆。

本小节实现的是输出驻留（output-stationary）的版本，意思是结果 C 的每个元素固定累加在一个 PE 里，输入的 A 和 B 则流过阵列。N × N 个 PE 对应 N × N 个输出，PE(i, j) 负责 C[i][j]。A 的第 i 行从阵列左边第 i 行的入口送入，每拍向右前进一格。B 的第 j 列从阵列上边第 j 列的入口送入，每拍向下前进一格。

![输出驻留脉动阵列。A 从左边、B 从上边错开送入，C 的每个元素累加在一个处理单元里。](fig/systolic.svg){width=58%}

两股数据必须在合适的时刻相遇。C[i][j] 需要 A[i][k] 和 B[k][j] 对每个 k 都在 PE(i, j) 同时出现。设 A[i][k] 在第 i + k 拍进入第 i 行的入口，也就是第 i 行比第 0 行晚 i 拍开始，它每拍右移一格，到达第 j 列时是第 i + k + j 拍。B[k][j] 在第 k + j 拍进入第 j 列的入口，每拍下移一格，到达第 i 行时也是第 i + j + k 拍。两者恰好在同一时刻到达 PE(i, j)，于是 PE(i, j) 在第 k + i + j 拍计算 A[i][k] × B[k][j] 并累加。这就是送入数据时要错开的原因，第 i 行晚 i 拍，第 j 列晚 j 拍。

```c
typedef struct { int v, ok; } Wire;  // 一个寄存器里的数据，ok 为 0 表示这一拍里没有有效数据（空泡）

static int A[N][N], B[N][N], C[N][N];
static Wire a[N][N], b[N][N];        // 处理单元 (i,j) 的两个输入寄存器

// 第 t 拍，第 i 行左边界送入 A[i][t-i]，第 j 列上边界送入 B[t-j][j]，其余时刻是空泡。
static Wire feed_a(int i, int t) {
  int k = t - i;
  Wire w = {0, 0};
  if (k >= 0 && k < N) { w.v = A[i][k]; w.ok = 1; }
  return w;
}
static Wire feed_b(int j, int t) {
  int k = t - j;
  Wire w = {0, 0};
  if (k >= 0 && k < N) { w.v = B[k][j]; w.ok = 1; }
  return w;
}
```

`Wire` 的 `ok` 为 0 表示这一拍没有有效数据，也就是流水线里常说的空泡（bubble）。`feed_a` 和 `feed_b` 给出边界在第 t 拍送入的数据，第 i 行第 t 拍送入 A[i][t − i]，下标不在 0 到 N − 1 之间时送入空泡。

## 逐拍的数据波前

每个周期里，所有 PE 同时用寄存器里的一对操作数做乘加，然后在时钟沿把 A 的数据右移、B 的数据下移，边界送入新数据。模拟器用两份副本表示同时更新，这与“计算机组成与单周期处理器”小节里状态机的写法是同一个道理。

```c
  for (;; t++) {
    int active = 0;
    for (int i = 0; i < N; i++)
      for (int j = 0; j < N; j++)
        if (a[i][j].ok && b[i][j].ok) { C[i][j] += a[i][j].v * b[i][j].v; active++; }
    if (active == 0) break;          // 阵列里已经没有有效数据，计算结束
    printf("cycle %d: active=%d\n", t, active);
    for (int i = 0; i < N; i++) {
      for (int j = 0; j < N; j++)
        if (a[i][j].ok && b[i][j].ok) printf(" %3d*%-3d", a[i][j].v, b[i][j].v);
        else printf("    .   ");
      printf("\n");
    }
    // 时钟沿：A 的数据向右移一格，B 的数据向下移一格，边界送入下一拍的数据。
    Wire na[N][N], nb[N][N];
    for (int i = 0; i < N; i++)
      for (int j = 0; j < N; j++) {
        na[i][j] = j == 0 ? feed_a(i, t + 1) : a[i][j - 1];
        nb[i][j] = i == 0 ? feed_b(j, t + 1) : b[i - 1][j];
      }
    for (int i = 0; i < N; i++)
      for (int j = 0; j < N; j++) { a[i][j] = na[i][j]; b[i][j] = nb[i][j]; }
  }
```

`run` 每拍打印每个 PE 这一拍看到的操作数，没有有效数据的 PE 打印一个点。N 为 4 时共 10 拍，第 3 拍和第 4 拍的输出如下。

```text
cycle 3: active=10
   7*11    5*7     3*3     1*-1 
   6*8     4*4     2*0      .   
   5*5     3*1      .       .   
   4*2      .       .       .   
cycle 4: active=12
    .      7*10    5*6     3*2  
   8*11    6*7     4*3     2*-1 
   7*8     5*4     3*0      .   
   6*5     4*1      .       .   
```

第 3 拍里，满足 0 ≤ 3 − i − j ≤ 3 的 PE 是 i + j ≤ 3 的 10 个单元，各自在做 k = 3 − i − j 的那一项。每一拍活跃的 PE 构成一条斜带，这条带自左上角出发，向右下方扫过整个阵列，这就是数据波前。

![N 为 4 时各拍的数据波前。格里的数字是该处理单元此拍正在累加的 k，空白的格没有有效数据。](fig/wave.svg){width=95%}

总拍数可以直接推出来。最早的一拍是第 0 拍，PE(0, 0) 开始做 k = 0 的乘加。最晚的是 PE(N − 1, N − 1) 做 k = N − 1，发生在第 (N − 1) + (N − 1) + (N − 1) = 3N − 3 拍。拍编号从 0 开始，所以总共需要 3N − 2 拍，N 为 4 时是 10 拍。`test.py` 检查模拟器报告的拍数是 3N − 2，C 与朴素三重循环的结果一致，每拍活跃的 PE 个数与斜带公式一致（满足 0 ≤ t − i − j ≤ N − 1 的 (i, j) 的个数），所有拍的活跃数之和为 N³，即恰好做了 N³ 次乘加，每个 PE 做了 N 次。

脉动阵列在 N² 个 PE 上用 3N − 2 拍做完 N³ 次乘加，利用率是 N³ / (N² × (3N − 2))，即 N / (3N − 2)。N 为 4 时只有 40%，N 很大时趋近三分之一。损失来自波前的启动和排空，那时阵列的一角空着。如果连续送入许多个矩阵，下一个矩阵紧跟着前一个进入，波前首尾相接，阵列几乎一直是满的。与此同时，对存储器的读取从每次乘加读两个操作数，降到只在边缘读入，A 和 B 的每个元素只从存储器读一次，总共 2N² 次，而不是前面的 2N³ 次。

## 向 AI 加速器与张量核衔接

脉动阵列与向量处理器的取向不同。向量处理器的每个车道独立工作，要靠向量寄存器堆供数，寄存器堆的读写口是主要开销。脉动阵列把数据传递直接放在相邻 PE 之间，省掉了绝大部分寄存器堆的读写，也用不着复杂的控制，所以在稠密矩阵乘上能效很高。代价是它只擅长这一类规则的计算。

Google 自 2015 年起部署、2016 年公布的第一代 TPU 用一个 256 × 256 的脉动阵列做 8 位整数矩阵乘，成为数据中心里第一批大规模部署的 AI 加速器。它采用的是权重驻留（weight-stationary）的变体，权重固定在 PE 里，激活值流过阵列，与本小节的输出驻留互为镜像。NVIDIA 从 Volta 开始在 GPU 里加入张量核（tensor core），一条指令完成一个小矩阵块的乘加，形式上就是把矩阵乘当作一条硬件指令。这些加速器在处理器之外是怎样连接、怎样搬数据、怎样与软件配合的，是第 7 章要讨论的问题。

![处理器与加速器的三种连接方式。](fig/accel.svg){width=88%}

连接方式大致有三类。最紧的一类把加速器做成处理器的扩展指令，操作数来自核内的寄存器，RISC-V 的自定义指令与 RoCC 接口就是这样。中间的一类把矩阵单元放进核内，作为一个新的执行单元，张量核即是如此。最松的一类把加速器挂在总线上，通过共享内存和 DMA 与处理器交换数据，大多数独立的 AI 加速器属于此类。耦合越紧，延迟越小，但对核的改动也越大。

::: 参见
想亲手试一试：RISC-V 向量扩展有开源实现 Ara，可以在仿真器里运行真实的 RVV 程序。
:::

## 参考来源

- David Patterson 与 John Hennessy 的《Computer Architecture: A Quantitative Approach》第 6 版，第 4 章 "Data-Level Parallelism in Vector, SIMD, and GPU Architectures"，涉及向量处理器、车道、链接、掩码、收集与分散
- Richard Russell：《The CRAY-1 Computer System》，Communications of the ACM，1978，涉及向量寄存器与链接执行
- RISC-V International：《RISC-V "V" Vector Extension》1.0 版，其中的编程模型、vsetvli 配置指令、向量装入与存储（步长与索引访存）各章
- H. T. Kung：《Why Systolic Architectures?》，IEEE Computer，1982
- Norman Jouppi 等：《In-Datacenter Performance Analysis of a Tensor Processing Unit》，ISCA 2017
- UC Berkeley CS61C：2020 秋 Lecture 32.1 "Flynn Taxonomy, SIMD Instructions" 与 Weekly Lecture 12 "SIMD"
- ETH Zürich《Computer Architecture》（Onur Mutlu）：SIMD 处理（向量与阵列处理器）和脉动阵列等讲座
- PULP 项目：Matheus Cavalcante 等关于 Ara 向量处理器的报告和 Ara 仓库文档

本小节的图均为本书自绘，源文件在 `fig/` 目录，代码在 `code/` 目录。
