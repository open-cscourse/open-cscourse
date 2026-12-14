/* 第 4 步：两件省通信的事。其一是梯度累积，连算 acc 个微批而只在最后一个微批之后同步一次，
   全局批量等于 mbs 乘 acc 乘进程数，每个优化器步骤里的集合通信次数却降到原来的 1/acc。
   其二是把梯度换成更短的格式再发：双精度、单精度和 bf16 的通信字节数成 4 比 2 比 1，
   换来的是求和结果的相对误差。
   用法：mpirun -np N ./d4 <优化器步数> */
#include "dp.h"
#include <stdint.h>

/* bf16 就是把 float 的低 16 位尾数去掉，这里按就近舍入到偶数做取整 */
static uint16_t f2bf(float x) {
  uint32_t u;
  memcpy(&u, &x, sizeof u);
  u += 0x7FFFu + ((u >> 16) & 1u);
  return (uint16_t)(u >> 16);
}
static float bf2f(uint16_t h) {
  uint32_t u = (uint32_t)h << 16;
  float x;
  memcpy(&x, &u, sizeof x);
  return x;
}
/* MPI 没有 bf16 这种数据类型，求和要自己写一个归约算子 */
static void bf_sum(void *in, void *inout, int *len, MPI_Datatype *dt) {
  (void)dt;
  const uint16_t *a = in;
  uint16_t *b = inout;
  for (int i = 0; i < *len; i++) b[i] = f2bf(bf2f(a[i]) + bf2f(b[i]));
}

int main(int argc, char **argv) {
  int rank, np;
  MPI_Init(&argc, &argv);
  MPI_Comm_rank(MPI_COMM_WORLD, &rank);
  MPI_Comm_size(MPI_COMM_WORLD, &np);
  int steps = argc > 1 ? atoi(argv[1]) : 6;

  /* 甲：同一个全局批量，用三种微批与累积步数的搭配跑出来，看损失是否一致 */
  const int mbs[] = {8, 4, 2}, acc[] = {1, 2, 4};
  for (int k = 0; k < 3; k++) {
    Net m;
    net_init(&m, DP_NL, DP_W, mbs[k]);
    long gbs = (long)mbs[k] * acc[k] * np;
    double loss = 0.0;
    long calls = 0;
    for (int s = 0; s < steps; s++) {
      net_zero(&m);                           /* 累积期间不清零，梯度自然相加 */
      double ls = 0.0;
      for (int u = 0; u < acc[k]; u++) {
        net_feed(&m, (long)s * gbs + (long)u * np * mbs[k] + (long)rank * mbs[k]);
        ls += net_step(&m, NULL, NULL);
      }
      MPI_Allreduce(MPI_IN_PLACE, m.g, (int)m.n, MPI_DOUBLE, MPI_SUM, MPI_COMM_WORLD);
      calls++;                                /* 一个优化器步骤只同步这一次 */
      net_update(&m, gbs, 0.02);
      double tot = 0.0;
      MPI_Allreduce(&ls, &tot, 1, MPI_DOUBLE, MPI_SUM, MPI_COMM_WORLD);
      loss = tot / (double)gbs;
    }
    if (rank == 0)
      printf("acc mbs=%d acc=%d dp=%d gbs=%ld calls=%ld naive_calls=%d loss=%.12f\n",
             mbs[k], acc[k], np, gbs, calls, steps * acc[k], loss);
  }

  /* 乙：把同一份梯度分别按双精度、单精度和 bf16 发出去，比字节数、耗时与误差 */
  Net m;
  net_init(&m, DP_NL, DP_W, 4);
  net_feed(&m, (long)rank * 4);
  net_zero(&m);
  net_step(&m, NULL, NULL);
  double *ref = dp_alloc(m.n), *out = dp_alloc(m.n);
  MPI_Allreduce(m.g, ref, (int)m.n, MPI_DOUBLE, MPI_SUM, MPI_COMM_WORLD);
  double scale = 0.0;
  for (long i = 0; i < m.n; i++) if (fabs(ref[i]) > scale) scale = fabs(ref[i]);

  MPI_Op bfop;
  MPI_Op_create(bf_sum, 1, &bfop);
  float *s32 = malloc((size_t)m.n * sizeof(float)), *r32 = malloc((size_t)m.n * sizeof(float));
  uint16_t *s16 = malloc((size_t)m.n * 2), *r16 = malloc((size_t)m.n * 2);
  for (long i = 0; i < m.n; i++) { s32[i] = (float)m.g[i]; s16[i] = f2bf((float)m.g[i]); }
  for (int k = 0; k < 3; k++) {
    double t = 1e18, err = 0.0;
    for (int rep = 0; rep < 5; rep++) {
      MPI_Barrier(MPI_COMM_WORLD);
      double t0 = MPI_Wtime();
      if (k == 0) MPI_Allreduce(m.g, out, (int)m.n, MPI_DOUBLE, MPI_SUM, MPI_COMM_WORLD);
      else if (k == 1) MPI_Allreduce(s32, r32, (int)m.n, MPI_FLOAT, MPI_SUM, MPI_COMM_WORLD);
      else MPI_Allreduce(s16, r16, (int)m.n, MPI_UINT16_T, bfop, MPI_COMM_WORLD);
      double d = MPI_Wtime() - t0;
      if (d < t) t = d;
    }
    for (long i = 0; i < m.n; i++) {
      double got = k == 0 ? out[i] : (k == 1 ? (double)r32[i] : (double)bf2f(r16[i]));
      if (fabs(got - ref[i]) > err) err = fabs(got - ref[i]);
    }
    double tmax = 0.0, emax = 0.0;
    MPI_Allreduce(&t, &tmax, 1, MPI_DOUBLE, MPI_MAX, MPI_COMM_WORLD);
    MPI_Allreduce(&err, &emax, 1, MPI_DOUBLE, MPI_MAX, MPI_COMM_WORLD);
    if (rank == 0)
      printf("prec name=%s np=%d bytes=%ld ms=%.3f rel=%.3e\n",
             k == 0 ? "f64" : (k == 1 ? "f32" : "bf16"), np,
             m.n * (k == 0 ? 8 : (k == 1 ? 4 : 2)), tmax * 1e3, emax / scale);
  }
  MPI_Op_free(&bfop);
  MPI_Finalize();
  return 0;
}
