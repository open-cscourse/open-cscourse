/* 第 2 步：通信与计算的比。每步要搬的字节数只由参数量决定，要算的浮点运算次数却正比于
   每个进程分到的样本数，所以两者之比只由“每进程的批量”说了算。本程序先量出本机的浮点
   速率，再代入 8.1.2 实测的 α 与带宽，算出通信占每步的比例，并解出两者相等的那个批量。
   用法：mpirun -np N ./d2 <α 微秒> <带宽 GB/s> */
#include "dp.h"

enum { NL = DP_NL, W = DP_W, CB = (int)sizeof(double) };

/* 环形全归约的代价由 2(N-1) 个延迟和每个进程收发的 2(N-1)/N 份数据两项构成 */
static double ring_ms(int np, long bytes, double a, double beta) {
  if (np < 2) return 0.0;
  return (2.0 * (np - 1) * a + 2.0 * (np - 1) / np * (double)bytes * beta) * 1e3;
}

int main(int argc, char **argv) {
  int rank, np;
  MPI_Init(&argc, &argv);
  MPI_Comm_rank(MPI_COMM_WORLD, &rank);
  MPI_Comm_size(MPI_COMM_WORLD, &np);
  double a = (argc > 1 ? atof(argv[1]) : 1.2) * 1e-6;        /* 取自 8.1.2 的本机实测 */
  double bw = (argc > 2 ? atof(argv[2]) : 2.2) * 1e9;
  double beta = 1.0 / bw;
  const int bs[] = {1, 2, 4, 8, 16, 32, 64};
  double f = 0.0;
  for (int k = 0; k < 7; k++) {
    Net m;
    net_init(&m, NL, W, bs[k]);
    double comp = 1e18, comm = 1e18;
    for (int rep = 0; rep < 3; rep++) {
      net_feed(&m, (long)rank * bs[k]);
      net_zero(&m);
      MPI_Barrier(MPI_COMM_WORLD);
      double t0 = MPI_Wtime();
      net_step(&m, NULL, NULL);
      double t1 = MPI_Wtime();
      MPI_Barrier(MPI_COMM_WORLD);
      double t2 = MPI_Wtime();
      MPI_Allreduce(MPI_IN_PLACE, m.g, (int)m.n, MPI_DOUBLE, MPI_SUM, MPI_COMM_WORLD);
      double t3 = MPI_Wtime();
      if (t1 - t0 < comp) comp = t1 - t0;
      if (t3 - t2 < comm) comm = t3 - t2;
    }
    double gcomp = 0.0, gcomm = 0.0;
    MPI_Allreduce(&comp, &gcomp, 1, MPI_DOUBLE, MPI_MAX, MPI_COMM_WORLD);
    MPI_Allreduce(&comm, &gcomm, 1, MPI_DOUBLE, MPI_MAX, MPI_COMM_WORLD);
    if (bs[k] == 64) f = net_flops(&m) / gcomp;     /* 批量最大的那一组最接近本机的峰值 */
    if (rank == 0)
      printf("row2 np=%d b=%d params=%ld bytes=%ld comp_ms=%.3f comm_ms=%.3f frac=%.4f"
             " model_comm_ms=%.3f\n",
             np, bs[k], m.n, m.n * CB, gcomp * 1e3, gcomm * 1e3,
             gcomm / (gcomp + gcomm), ring_ms(np, m.n * CB, a, beta));
  }
  if (rank == 0) {
    long P = (long)NL * ((long)W * W + W), K = P * CB;
    /* 通信与计算相等的那个批量：6·nl·b·w²/F = 2(N-1)α + 2(N-1)/N·K·β */
    double per = 6.0 * NL * (double)W * W / f;
    printf("head np=%d gflops=%.3f alpha_us=%.3f bw_gbs=%.3f params=%ld bytes=%ld"
           " flops_per_byte=%.3f\n",
           np, f * 1e-9, a * 1e6, bw * 1e-9, P, K, f / bw);
    for (int n = 2; n <= 1024; n *= 2)
      printf("balance np=%d bstar=%.2f\n", n, ring_ms(n, K, a, beta) * 1e-3 / per);
    /* 换成每个梯度 2 字节的低精度格式，临界批量按比例缩小 */
    printf("balance_bf16 np=%d bstar=%.2f\n", 64, ring_ms(64, K / 4, a, beta) * 1e-3 / per);
  }
  MPI_Finalize();
  return 0;
}
