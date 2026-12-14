/* 第 3 步：六种集合操作各跑一遍，逐个核对语义，并验证全归约等于归约散播加全收集。
   用法：mpirun -np <N> ./r3 [每段元素个数] */
#include "cc.h"

static int rank, np;
static long seg;

static void say(const char *op, int ok, long in, long out) {
  int all = 0;
  MPI_Reduce(&ok, &all, 1, MPI_INT, MPI_MIN, 0, MPI_COMM_WORLD);
  if (rank == 0) printf("op=%s np=%d ok=%d in=%ld out=%ld\n", op, np, all, in, out);
}

int main(int argc, char **argv) {
  MPI_Init(&argc, &argv);
  MPI_Comm_rank(MPI_COMM_WORLD, &rank);
  MPI_Comm_size(MPI_COMM_WORLD, &np);
  seg = argc > 1 ? atol(argv[1]) : 1L << 16;
  long n = seg * np;                          /* 整个向量：每个进程占一段 */
  double *a = cc_alloc(n), *b = cc_alloc(n), *c = cc_alloc(n), *d = cc_alloc(n);

  /* 广播：0 号进程缓冲区的内容复制到所有进程 */
  for (long i = 0; i < n; i++) a[i] = rank == 0 ? cc_init_val(i, 0) : -1;
  MPI_Bcast(a, (int)n, MPI_DOUBLE, 0, MPI_COMM_WORLD);
  int ok = 1;
  for (long i = 0; i < n; i++) if (a[i] != cc_init_val(i, 0)) ok = 0;
  say("broadcast", ok, n * ELEM, n * ELEM);

  /* 归约：逐元素求和，结果只出现在 0 号进程 */
  cc_init(a, n, rank);
  for (long i = 0; i < n; i++) b[i] = -1;
  MPI_Reduce(a, b, (int)n, MPI_DOUBLE, MPI_SUM, 0, MPI_COMM_WORLD);
  ok = rank == 0 ? cc_check(b, n, 0, np) : 1;
  say("reduce", ok, n * ELEM, rank == 0 ? n * ELEM : 0);

  /* 全归约：同样求和，但每个进程都拿到完整结果 */
  MPI_Allreduce(a, b, (int)n, MPI_DOUBLE, MPI_SUM, MPI_COMM_WORLD);
  say("allreduce", cc_check(b, n, 0, np), n * ELEM, n * ELEM);

  /* 全收集：各进程交出一段，拼成完整向量后每个进程都有一份 */
  for (long i = 0; i < seg; i++) c[i] = cc_init_val(rank * seg + i, rank);
  MPI_Allgather(c, (int)seg, MPI_DOUBLE, d, (int)seg, MPI_DOUBLE, MPI_COMM_WORLD);
  ok = 1;
  for (int r = 0; r < np; r++)
    for (long i = 0; i < seg; i++)
      if (d[r * seg + i] != cc_init_val(r * seg + i, r)) ok = 0;
  say("allgather", ok, seg * ELEM, n * ELEM);

  /* 归约散播：求和之后按进程号切开，每个进程只留自己那一段 */
  MPI_Reduce_scatter_block(a, c, (int)seg, MPI_DOUBLE, MPI_SUM, MPI_COMM_WORLD);
  say("reduce_scatter", cc_check(c, seg, rank * seg, np), n * ELEM, seg * ELEM);

  /* 全对全：本进程的第 j 段发给 j 号进程，收到的第 i 段来自 i 号进程 */
  for (int r = 0; r < np; r++)
    for (long i = 0; i < seg; i++) a[r * seg + i] = (rank + 1) * 1000.0 + r + 1;
  MPI_Alltoall(a, (int)seg, MPI_DOUBLE, d, (int)seg, MPI_DOUBLE, MPI_COMM_WORLD);
  ok = 1;
  for (int r = 0; r < np; r++)
    for (long i = 0; i < seg; i++)
      if (d[r * seg + i] != (r + 1) * 1000.0 + rank + 1) ok = 0;
  say("alltoall", ok, n * ELEM, n * ELEM);

  /* 组合关系：归约散播之后再全收集，结果与直接全归约逐位相同 */
  cc_init(a, n, rank);
  MPI_Reduce_scatter_block(a, c, (int)seg, MPI_DOUBLE, MPI_SUM, MPI_COMM_WORLD);
  MPI_Allgather(c, (int)seg, MPI_DOUBLE, d, (int)seg, MPI_DOUBLE, MPI_COMM_WORLD);
  MPI_Allreduce(a, b, (int)n, MPI_DOUBLE, MPI_SUM, MPI_COMM_WORLD);
  ok = 1;
  for (long i = 0; i < n; i++) if (d[i] != b[i]) ok = 0;
  say("rs_plus_ag", ok, n * ELEM, n * ELEM);

  /* 组合关系：收集到 0 号进程之后再广播，等于全收集 */
  for (long i = 0; i < seg; i++) c[i] = cc_init_val(rank * seg + i, rank);
  MPI_Gather(c, (int)seg, MPI_DOUBLE, a, (int)seg, MPI_DOUBLE, 0, MPI_COMM_WORLD);
  MPI_Bcast(a, (int)n, MPI_DOUBLE, 0, MPI_COMM_WORLD);
  MPI_Allgather(c, (int)seg, MPI_DOUBLE, d, (int)seg, MPI_DOUBLE, MPI_COMM_WORLD);
  ok = 1;
  for (long i = 0; i < n; i++) if (a[i] != d[i]) ok = 0;
  say("gather_plus_bcast", ok, seg * ELEM, n * ELEM);

  free(a); free(b); free(c); free(d);
  MPI_Finalize();
  return 0;
}
