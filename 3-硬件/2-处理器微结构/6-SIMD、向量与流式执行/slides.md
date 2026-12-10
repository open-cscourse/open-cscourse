# SIMD、向量与流式执行

## 标量循环一次处理一个元素

<!-- 大纲 从标量循环到打包 SIMD -->

::: {.并排 left=55%}
![](fig/scalar.svg){width=100%}

```c
void saxpy(int n, float a, const float *x, float *y) {
  for (int i = 0; i < n; i++)
    y[i] = a * x[i] + y[i];
}
```
:::

saxpy 的各次迭代互不依赖，这种性质叫作数据级并行。标量处理器每个周期最多处理一个元素，每个元素都要付出取指和译码的开销。

## 打包 SIMD 一条指令处理四个元素

::: {.并排 left=40%}
![](fig/simd.svg){width=100%}

```c
void saxpy(int n, float a, const float *x, float *y) {
  v4sf va = {a, a, a, a};
  for (int i = 0; i < n; i += 4)
    vstore(y + i, va * vload(x + i) + vload(y + i));
}
```
:::

128 位寄存器分成四个分道，用 GCC 的向量扩展写出的乘加会被编译成 SSE 或 NEON 的指令，四个分道在同一个周期里各算一个元素。

## SIMD 的宽度写死在指令里

::: {.并排 left=50%}
![](fig/tail.svg){width=100%}

```c
void saxpy(int n, float a, const float *x, float *y) {
  v4sf va = {a, a, a, a};
  int i = 0;
  for (; i + 4 <= n; i += 4)
    vstore(y + i, va * vload(x + i) + vload(y + i));
  for (; i < n; i++)
    y[i] = a * x[i] + y[i];
}
```
:::

元素个数不是四的倍数时，要补一个标量的尾部循环。更宽的寄存器还需要重写程序，因为宽度被编码在指令里。

## 向量长度寄存器让程序不再依赖宽度

<!-- 大纲 向量处理器 -->

::: {.并排 left=52%}
![](fig/vsetvl.svg){width=100%}

```c
static inline int vsetvl(int avl) {
  vl = avl < VLMAX ? avl : VLMAX;
  vl_log[nlog++] = vl;
  return vl;
}
```
:::

程序每一轮向硬件报告还剩多少元素，硬件回答本轮处理几个。向量长度由硬件决定，同一段程序可以在不同宽度的机器上运行。

## strip-mining 循环

::: {.并排 left=52%}
![](fig/vsetvl.svg){width=100%}

```c
void saxpy(int n, float a, const float *x, float *y) {
  while (n > 0) {
    int k = vsetvl(n);
    vle(0, x);
    vle(1, y);
    vfmacc_vf(1, a, 0);
    vse(1, y);
    x += k; y += k; n -= k;
  }
}
```
:::

循环每一轮用 vsetvl 取得 k，处理 k 个元素之后推进指针。最后一轮自然变短，不需要单独的尾部循环。

## 车道让一条向量指令在每个周期处理多个元素

![](fig/lanes.svg){width=50%}

元素按车道交错存放，每个车道有自己的寄存器堆切片和功能单元。增加车道只需复制结构，程序不必改变。

## 链接让相邻的向量指令首尾相接

::: {.并排 left=60%}
![](fig/chain.svg){width=100%}

```c
void saxpy(int n, float a, const float *x, float *y) {
  vsetvl(n);
  tvle(0, x);
  tvle(1, y);
  tvfmul_vf(2, 0, a);
  tvfadd_vv(3, 2, 1);
  tvse(3, y);
}
```
:::

后一条指令在前一条产生出第一组结果之后立即开始。八个元素、两个车道时，saxpy 的五条指令从 27 个周期缩短到 16 个周期。

## 周期模型为每条指令计算开始的周期

```c
static inline void issue(int unit, int lat, int vd, int vs1, int vs2) {
  int groups = (vl + lanes - 1) / lanes;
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
```

一条指令在功能单元空闲、源寄存器就绪时开始。不链接时源寄存器就绪指全部元素写好，链接时只要第一组元素写好。

## 掩码使条件循环不再需要分支

<!-- 大纲 掩码、收集与分散 -->

::: {.并排 left=36%}
![](fig/mask.svg){width=72%}

```c
void saxpy_pos(int n, float a, const float *x, float *y) {
  while (n > 0) {
    int k = vsetvl(n);
    vle(0, x);
    vle(1, y);
    vmfgt_vf(0, 0.0f);
    vfmacc_vf_m(1, a, 0);
    vse(1, y);
    x += k; y += k; n -= k;
  }
}
```
:::

比较产生掩码，带掩码的乘加只更新掩码为 1 的元素，被屏蔽的元素保持原值。

## 步长访存、收集与分散

::: 上下
![](fig/stride.svg){width=40%}

```c
// 收集：y[i] += a * x[idx[i]]，x 的访问顺序由 idx 决定。
void gather_saxpy(int n, float a, const float *x, const int *idx, float *y) {
  while (n > 0) {
    int k = vsetvl(n);
    vle_i(0, idx);
    vluxei(0, x, 0);
    vle(1, y);
    vfmacc_vf(1, a, 0);
    vse(1, y);
    idx += k; y += k; n -= k;
  }
}
```
:::

连续、步长和索引是三种访存模式。索引访存的每个元素可能落在不同的缓存行上，是向量存储系统中最难设计的部分。

## 矩阵乘法中每个元素被使用多次

<!-- 大纲 脉动阵列 -->

::: {.并排 left=48%}
![](fig/reuse.svg){width=100%}

```c
void matmul(void) {
  for (int i = 0; i < N; i++)
    for (int j = 0; j < N; j++) {
      int s = 0;
      for (int k = 0; k < N; k++) {
        s += A[i][k] * B[k][j];
        use_a[i][k]++;
        use_b[k][j]++;
      }
      C[i][j] = s;
    }
}
```
:::

N 为 4 时共读取 128 次操作数，只有 32 个不同的数据。脉动阵列让数据在处理单元之间传递，每个元素只从存储器读取一次。

## 脉动阵列让数据错开送入并相互传递

::: {.并排 left=45%}
![](fig/systolic.svg){width=82%}

```c
typedef struct { int v, ok; } Wire;

static int A[N][N], B[N][N], C[N][N];
static Wire a[N][N], b[N][N];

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
:::

A 的第 i 行晚 i 拍从左边送入，B 的第 j 列晚 j 拍从上边送入，A[i][k] 与 B[k][j] 在第 i + j + k 拍同时到达处理单元 (i, j)。

## 每个时钟沿所有处理单元同时更新

::: {.并排 left=36%}
![](fig/systolic.svg){width=100%}

```c
  for (;; t++) {
    int active = 0;
    for (int i = 0; i < N; i++)
      for (int j = 0; j < N; j++)
        if (a[i][j].ok && b[i][j].ok) { C[i][j] += a[i][j].v * b[i][j].v; active++; }
    if (active == 0) break;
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
:::

每拍先让所有处理单元乘加，再把 A 右移、B 下移。计算最晚在第 3N − 3 拍结束，共 3N − 2 拍，N 为 4 时是 10 拍。

## 活跃的处理单元构成一条斜带向右下方扫过

::: 上下
![](fig/wave.svg){width=70%}

```text
cycle 3: active=10
   7*11    5*7     3*3     1*-1 
   6*8     4*4     2*0      .   
   5*5     3*1      .       .   
   4*2      .       .       .   
```
:::

模拟器打印出第 3 拍的数据波前。N 为 4 时，各拍活跃的单元数依次是 1、3、6、10、12、12、10、6、3、1，总和为 64，等于 N³。

## 脉动阵列与 AI 加速器和张量核

<!-- 大纲 通向 AI 加速器 -->

![](fig/accel.svg){width=74%}

TPU 的核心是一个大型脉动阵列，GPU 的张量核把一个小矩阵块的乘加做成一条指令。它们与处理器的连接方式不同，第 7 章会继续讨论。
