/* 第 4 步：先在本机量出延迟 α 与每字节时间 β，再用代价模型算出三种算法的预测耗时
   和树形与环形的交叉点，最后给出库自己选出的全归约耗时。
   用法：mpirun -np <N> ./r4 */
#include "cc.h"
#include <math.h>

static double ping_pong(int rank, long bytes, int iters) {   /* 返回单程时间，单位秒 */
  char *buf = cc_alloc(bytes / ELEM + 1);
  double best = 1e9;
  for (int t = 0; t < 5; t++) {
    MPI_Barrier(MPI_COMM_WORLD);
    double t0 = MPI_Wtime();
    for (int i = 0; i < iters; i++) {
      if (rank == 0) {
        MPI_Send(buf, (int)bytes, MPI_BYTE, 1, TAG, MPI_COMM_WORLD);
        MPI_Recv(buf, (int)bytes, MPI_BYTE, 1, TAG, MPI_COMM_WORLD, MPI_STATUS_IGNORE);
      } else if (rank == 1) {
        MPI_Recv(buf, (int)bytes, MPI_BYTE, 0, TAG, MPI_COMM_WORLD, MPI_STATUS_IGNORE);
        MPI_Send(buf, (int)bytes, MPI_BYTE, 0, TAG, MPI_COMM_WORLD);
      }
    }
    double dt = (MPI_Wtime() - t0) / (2.0 * iters);
    if (rank == 0 && dt < best) best = dt;
  }
  free(buf);
  return best;
}

static double t_naive(int np, double bytes, double a, double b) {
  return 2.0 * (np - 1) * (a + bytes * b);
}
static double t_tree(int np, double bytes, double a, double b) {
  double l = ceil(log2((double)np));
  return 2.0 * l * (a + bytes * b);
}
static double t_ring(int np, double bytes, double a, double b) {
  return 2.0 * (np - 1) * a + 2.0 * (np - 1) / np * bytes * b;
}
/* 树形与环形相等时的消息大小，单位字节 */
static double crossover(int np, double a, double b) {
  double l = ceil(log2((double)np));
  return a * (np - 1 - l) / (b * (l - (double)(np - 1) / np));
}

int main(int argc, char **argv) {
  (void)argv;
  MPI_Init(&argc, &argv);
  int rank, np;
  MPI_Comm_rank(MPI_COMM_WORLD, &rank);
  MPI_Comm_size(MPI_COMM_WORLD, &np);

  double a = ping_pong(rank, 8, 2000);                   /* 8 字节的单程时间就是 α */
  double big = ping_pong(rank, 8L << 20, 20);            /* 8 MiB 的单程时间 */
  double b = (big - a) / (double)(8L << 20);             /* 扣掉 α 之后摊到每个字节 */
  if (rank == 0)
    printf("alpha_us=%.3f beta_ns_per_kib=%.3f bw_gbs=%.3f ratio_bytes=%.0f\n",
           a * 1e6, b * 1e9 * 1024, 1e-9 / b, a / b);

  if (rank == 0) {
    for (int n = 4; n <= 256; n *= 4)
      printf("cross np=%d bytes=%.0f\n", n, crossover(n, a, b));
    long sizes[] = { 1L << 10, 1L << 15, 1L << 20, 1L << 25 };
    for (int i = 0; i < 4; i++)
      for (int n = 8; n <= 128; n *= 4)
        printf("model np=%d bytes=%ld naive_us=%.2f tree_us=%.2f ring_us=%.2f\n", n, sizes[i],
               t_naive(n, (double)sizes[i], a, b) * 1e6, t_tree(n, (double)sizes[i], a, b) * 1e6,
               t_ring(n, (double)sizes[i], a, b) * 1e6);
  }

  for (long k = 1; k <= (1L << 20); k *= 1024) {         /* 库自己选算法时的实测耗时 */
    double *x = cc_alloc(k), *y = cc_alloc(k);
    cc_init(x, k, rank);
    double best = 1e9;
    for (int t = 0; t < 7; t++) {
      MPI_Barrier(MPI_COMM_WORLD);
      double t0 = MPI_Wtime();
      for (int i = 0; i < 20; i++) MPI_Allreduce(x, y, (int)k, MPI_DOUBLE, MPI_SUM, MPI_COMM_WORLD);
      double dt = (MPI_Wtime() - t0) / 20.0;
      if (dt < best) best = dt;
    }
    int ok = cc_check(y, k, 0, np);
    int all = 0;
    MPI_Reduce(&ok, &all, 1, MPI_INT, MPI_MIN, 0, MPI_COMM_WORLD);
    if (rank == 0) printf("lib np=%d bytes=%ld ok=%d us=%.3f\n", np, k * ELEM, all, best * 1e6);
    free(x); free(y);
  }

  MPI_Finalize();
  return 0;
}
