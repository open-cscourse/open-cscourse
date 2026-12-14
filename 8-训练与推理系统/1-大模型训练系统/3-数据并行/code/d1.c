/* 第 1 步：数据并行的语义。把全局批次切给 np 个进程再把梯度加起来，得到的东西应当就是
   单进程用同样大的批次算出来的梯度。这里把三种算法的结果逐位对照：按进程号次序归约、
   调库的全归约，以及单进程一次算完整批。
   用法：mpirun -np N ./d1 <全局批量> */
#include "dp.h"

int main(int argc, char **argv) {
  int rank, np;
  MPI_Init(&argc, &argv);
  MPI_Comm_rank(MPI_COMM_WORLD, &rank);
  MPI_Comm_size(MPI_COMM_WORLD, &np);
  long gbs = argc > 1 ? atol(argv[1]) : 64;
  Net m;
  net_init(&m, DP_NL, DP_W, (int)(gbs / np));
  net_feed(&m, (long)rank * m.b);
  net_zero(&m);
  net_step(&m, NULL, NULL);

  /* 其一：按进程号从小到大串成一条链，0 号进程收一个加一个，求和的次序完全确定 */
  double *ord = dp_alloc(m.n);
  memcpy(ord, m.g, (size_t)m.n * sizeof(double));
  if (rank == 0) {
    double *tmp = dp_alloc(m.n);
    for (int r = 1; r < np; r++) {
      MPI_Recv(tmp, (int)m.n, MPI_DOUBLE, r, 1, MPI_COMM_WORLD, MPI_STATUS_IGNORE);
      for (long i = 0; i < m.n; i++) ord[i] += tmp[i];
    }
    free(tmp);
  } else {
    MPI_Send(m.g, (int)m.n, MPI_DOUBLE, 0, 1, MPI_COMM_WORLD);
  }

  /* 其二：直接调库的全归约，求和的次序由库里的算法决定 */
  double *all = dp_alloc(m.n);
  MPI_Allreduce(m.g, all, (int)m.n, MPI_DOUBLE, MPI_SUM, MPI_COMM_WORLD);

  /* 各进程更新之后参数是否仍然逐位相同：把 0 号进程的参数广播下来逐位比 */
  memcpy(m.g, all, (size_t)m.n * sizeof(double));
  net_update(&m, gbs, 0.02);
  double *ref = dp_alloc(m.n);
  memcpy(ref, m.p, (size_t)m.n * sizeof(double));
  MPI_Bcast(ref, (int)m.n, MPI_DOUBLE, 0, MPI_COMM_WORLD);
  long diff = 0, alldiff = 0;
  for (long i = 0; i < m.n; i++) if (memcmp(&ref[i], &m.p[i], sizeof(double)) != 0) diff++;
  MPI_Reduce(&diff, &alldiff, 1, MPI_LONG, MPI_SUM, 0, MPI_COMM_WORLD);

  if (rank == 0) {
    /* 其三：单进程把整批一次算完，批维度上的累加是一条龙 */
    Net big;
    net_init(&big, DP_NL, DP_W, (int)gbs);
    net_feed(&big, 0);
    net_zero(&big);
    net_step(&big, NULL, NULL);
    /* 其四：单进程逐块算，每块单独清零，再把各块的和按块号加起来 */
    Net blk;
    net_init(&blk, DP_NL, DP_W, (int)(gbs / np));
    double *sum = dp_alloc(blk.n);
    for (int r = 0; r < np; r++) {
      net_feed(&blk, (long)r * blk.b);
      net_zero(&blk);
      net_step(&blk, NULL, NULL);
      for (long i = 0; i < blk.n; i++) sum[i] += blk.g[i];
    }
    long bit_ord = 0, bit_all = 0;
    double rel_all = 0.0, rel_big = 0.0, scale = 0.0;
    for (long i = 0; i < m.n; i++) {
      if (memcmp(&ord[i], &sum[i], sizeof(double)) != 0) bit_ord++;
      if (memcmp(&all[i], &sum[i], sizeof(double)) != 0) bit_all++;
      double s = fabs(sum[i]);
      if (s > scale) scale = s;
      if (fabs(all[i] - sum[i]) > rel_all) rel_all = fabs(all[i] - sum[i]);
      if (fabs(big.g[i] - sum[i]) > rel_big) rel_big = fabs(big.g[i] - sum[i]);
    }
    printf("np=%d gbs=%ld params=%ld ordered_bitdiff=%ld lib_bitdiff=%ld"
           " lib_rel=%.3e whole_rel=%.3e param_bitdiff=%ld\n",
           np, gbs, m.n, bit_ord, bit_all, rel_all / scale, rel_big / scale, alldiff);
  }
  MPI_Finalize();
  return 0;
}
