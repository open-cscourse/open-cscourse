/* 第 0 步：把一个固定大小的全局批次切给 np 个进程，各进程算各自那一份的梯度，
   再用一次全归约把梯度加起来、除以全局批量后更新参数。np 为 1 时就是单进程基线。
   先按原样计时量出每步的墙钟时间，再加一道屏障跑一遍，把“等最慢的进程”与“真正在搬字节”
   这两段分开。用法：mpirun -np N ./d0 <全局批量> <步数> */
#include "dp.h"

static double run(Net *m, int rank, int np, long gbs, int steps, int split,
                  double *wait, double *comm, double *loss0, double *loss1) {
  double tw = 0.0, tc = 0.0;
  MPI_Barrier(MPI_COMM_WORLD);
  double t0 = MPI_Wtime();
  for (int s = 0; s < steps; s++) {
    net_feed(m, (long)s * gbs + (long)rank * m->b);   /* 各进程拿同一批次里不同的那一段 */
    net_zero(m);
    double ls = net_step(m, NULL, NULL), tot = 0.0;
    double c0 = MPI_Wtime();
    if (split) MPI_Barrier(MPI_COMM_WORLD);
    double c1 = MPI_Wtime();
    MPI_Allreduce(MPI_IN_PLACE, m->g, (int)m->n, MPI_DOUBLE, MPI_SUM, MPI_COMM_WORLD);
    tw += c1 - c0;
    tc += MPI_Wtime() - c1;
    net_update(m, gbs, 0.02);
    MPI_Allreduce(&ls, &tot, 1, MPI_DOUBLE, MPI_SUM, MPI_COMM_WORLD);
    if (s == 0) *loss0 = tot / (double)gbs;
    *loss1 = tot / (double)gbs;
  }
  double t = (MPI_Wtime() - t0) / steps, tmax = 0.0;
  MPI_Allreduce(&t, &tmax, 1, MPI_DOUBLE, MPI_MAX, MPI_COMM_WORLD);
  tw /= steps; tc /= steps;
  MPI_Allreduce(&tw, wait, 1, MPI_DOUBLE, MPI_MAX, MPI_COMM_WORLD);
  MPI_Allreduce(&tc, comm, 1, MPI_DOUBLE, MPI_MAX, MPI_COMM_WORLD);
  (void)np;
  return tmax;
}

int main(int argc, char **argv) {
  int rank, np;
  MPI_Init(&argc, &argv);
  MPI_Comm_rank(MPI_COMM_WORLD, &rank);
  MPI_Comm_size(MPI_COMM_WORLD, &np);
  long gbs = argc > 1 ? atol(argv[1]) : 256;
  int steps = argc > 2 ? atoi(argv[2]) : 20;
  Net m;
  net_init(&m, DP_NL, DP_W, (int)(gbs / np));
  double w = 0.0, c = 0.0, l0 = 0.0, l1 = 0.0;
  run(&m, rank, np, gbs, 2, 0, &w, &c, &l0, &l1);     /* 先空跑两步把缓存和通信通路热起来 */
  double t = run(&m, rank, np, gbs, steps, 0, &w, &c, &l0, &l1);
  run(&m, rank, np, gbs, steps, 1, &w, &c, &l0, &l1); /* 再加屏障跑一遍，拆开等待与搬运 */
  if (rank == 0)
    printf("np=%d gbs=%ld b=%d params=%ld step_ms=%.3f wait_ms=%.3f comm_ms=%.3f"
           " gflops=%.3f loss0=%.6f loss1=%.6f\n",
           np, gbs, m.b, m.n, t * 1e3, w * 1e3, c * 1e3,
           net_flops(&m) * np / t * 1e-9, l0, l1);
  MPI_Finalize();
  return 0;
}
