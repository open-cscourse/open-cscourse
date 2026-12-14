# 并行编程接口

## 同一个循环的两条并行轴

<!-- 大纲 编译器能做的与做不到的 -->

::: {.并排 left=48%}
![](fig/ortho.svg){width=96%}

```c
double integrate(const double *a, long n) {
  double s = 0;
  for (long i = 0; i < n; i++) s += horner(a[i]);
  return s;
}
```
:::

一条指令同时处理几个数与有几条执行流是两条正交的轴。本机上只走横轴 11.8 倍，只走纵轴 2.0 倍，两条都走 27.9 倍。

## 编译器自己向量化到什么程度

![](fig/autovec.svg){width=94%}

`-O2` 嫌不划算而放弃，`-O3` 只敢用基准指令集里的 128 位向量，`-march=native` 放开到 256 位并用上 FMA。再快的三倍来自 `-ffast-math`：浮点加法不满足结合律，不允许重排时各条车道的部分和只能按源码次序逐个加回去。

## 四条车道、尾部与水平相加

<!-- 大纲 手写向量指令 -->

::: 上下
![](fig/lanes.svg){width=74%}

```c
  for (; i + 4 <= n; i += 4) {
    __m256d x = align ? _mm256_load_pd(a + i) : _mm256_loadu_pd(a + i);
    __m256d v = _mm256_set1_pd(1.0 / TERMS);
    for (int k = TERMS - 1; k >= 1; k--)
      v = _mm256_add_pd(_mm256_mul_pd(v, x), _mm256_set1_pd(1.0 / k));
    s = _mm256_add_pd(s, v);
  }
```
:::

内建函数与汇编指令一一对应，名字的格式是 `_mm<位宽>_<操作>_<元素类型>`。要自己管的是装载的对齐、不够一个宽度的尾部，以及归约最后那一步的水平相加。

## 两种宽度，以及本机没有的那一种

::: 上下
![](fig/width.svg){width=56%}

```c
static inline double hsum256(__m256d v) {
  __m128d p = _mm_add_pd(_mm256_castpd256_pd128(v), _mm256_extractf128_pd(v, 1));
  return _mm_cvtsd_f64(_mm_hadd_pd(p, p));
}
```
:::

宽度翻倍时间减半，再往上的三倍来自用四个累加器填满流水线。本机 `/proc/cpuinfo` 里没有任何 `avx512` 项，512 位向量在这台机器上不存在。

## 一行指示符把循环分给几条线程

<!-- 大纲 OpenMP 的指示符与子句 -->

```c
static double sum_omp(int nt) {
  double s = 0;
#pragma omp parallel for num_threads(nt) reduction(+ : s)
  for (long i = 0; i < NS; i++) s += horner(a[i]);
  return s;
}
```

实测两条线程 1.96 倍、四条 1.99 倍，与 5.1.1 手写 pthreads 的 1.94 和 2.06 落在同一个区间：几十行创建、传参、汇合的代码换来的加速比，与这里的一行指示符完全一样。

## 共享还是私有，归约子句管哪一件

::: 上下
![](fig/scope.svg){width=58%}

```c
static double sum_race(int nt) {
  double s = 0;
#pragma omp parallel for num_threads(nt)
  for (long i = 0; i < NS; i++) s += horner(a[i]);
  return s;
}
```
:::

少写一个 `reduction(+ : s)`，`s` 就是共享的，实测跑出 0.3146 和 0.2677 而准确值是 0.5822。规范还写明合并的次序未指定，浮点结果不保证逐位可重复。

## 三种调度方式与负载不均的循环

::: 上下
![](fig/sched.svg){width=42%}

```c
  omp_set_schedule(kind, 0);
#pragma omp parallel for num_threads(nt) reduction(+ : s) schedule(runtime)
  for (int j = 0; j < NCH; j++) {
    double p = 0;
    for (long i = bound(j); i < bound(j + 1); i++) p += horner(a[i]);
    s += p;
  }
```
:::

第 j 块的工作量正比于 j+1 时，静态调度让后一条线程扛下 74.6% 的活，预测 1.34 倍、实测 1.339 倍；动态与导引都拿到 1.97 倍。

## 向量与线程叠加

<!-- 大纲 叠加、消息传递与协程 -->

```c
#pragma omp parallel for num_threads(nt) reduction(+ : s) schedule(static)
  for (int j = 0; j < NB; j++) {
    long lo = NS / NB * j, hi = lo + NS / NB;
    s += kind == 0 ? block_scalar(lo, hi) : kind == 1 ? block_vec(lo, hi)
       : kind == 2 ? block_plain(lo, hi) : block_plain_vec(lo, hi);
  }
```

向量 11.8 倍乘线程 2.0 倍是 23.4，实测 27.9 倍还高了两成：向量版的依赖链更长，第二份硬件现场因此比在标量版里有用。那 11.8 倍里只有 4 倍来自车道数。

## 先向量化还是先多线程

```c
static double block_plain(long lo, long hi) {
  double s = 0;
  for (long i = lo; i < hi; i++) s += a[i];
  return s;
}
```

把每个元素上的 15 次乘加换成一次加法，向量化就只剩 2.33 倍，四条线程的向量版跑到每秒 25.8 GB 而算术受限的那个循环只用到 9.4 GB。先估算术强度：强度高的先向量化，强度低的两条路都帮不上忙。

## 地址空间不共享的那一种

```c
  t0 = MPI_Wtime();
  for (int r = 0; r < COMM_REPS; r++)
    MPI_Reduce(&local, &total, 1, MPI_DOUBLE, MPI_SUM, 0, MPI_COMM_WORLD);
  double t_red = (MPI_Wtime() - t0) / COMM_REPS;
```

几个进程各有自己的地址空间，样本数组因此每个进程只生成自己那一段，部分和要显式搬过去才汇得起来。实测两个进程 1.99 倍，而一次只含一个双精度数的归约要 1.9 到 5.1 微秒。

## MPI_Send 返回了不等于对方收到了

```c
    if (rank == 0) {
      p2p = local;
      for (int src = 1; src < np; src++) {
        double x;
        MPI_Recv(&x, 1, MPI_DOUBLE, src, 7, MPI_COMM_WORLD, MPI_STATUS_IGNORE);
        p2p += x;
      }
    } else {
      MPI_Send(&local, 1, MPI_DOUBLE, 0, 7, MPI_COMM_WORLD);
    }
```

标准模式的发送返回只意味着发送缓冲区可以再改，消息是进了系统缓冲区还是送到了对方由实现决定，因此它是非局部的。两个进程都先发后收在小消息上往往没事，消息一大就死锁，稳妥的写法是收发错开或改用非阻塞的一对。

## 协程把调度搬到用户态

```go
func sumGo(a []float64, nb int) float64 {
	ch := make(chan float64, nb)
	for j := 0; j < nb; j++ {
		lo, hi := len(a)/nb*j, len(a)/nb*(j+1)
		go func(seg []float64) { ch <- block(seg) }(a[lo:hi])
	}
	s := 0.0
	for j := 0; j < nb; j++ {
		s += <-ch
	}
	return s
}
```

创建并汇合一个协程实测 0.392 微秒，而 4.1.6 测得一条线程要 41.5 微秒。通道的接收既取到数据也等到那个协程算完，Go 的内存模型规定一次发送同步先于对应接收的完成。

## 四种接口各自交给程序员什么

![](fig/interfaces.svg){width=80%}

越往右一次能调动的机器越多，要亲手写的东西也越多。向量内建函数藏起取指与译码，OpenMP 藏起线程的创建与汇合，MPI 连地址空间都不共享，而协程解决的是执行流太贵所以不敢多开。
