/* 第 2 步：环形全归约。把数据切成 N 段，先沿环归约散播再沿环全收集。
   用法：mpirun -np <N> ./r2 [元素个数] */
#include "cc.h"

int main(int argc, char **argv) {
  MPI_Init(&argc, &argv);
  int rank, np;
  MPI_Comm_rank(MPI_COMM_WORLD, &rank);
  MPI_Comm_size(MPI_COMM_WORLD, &np);
  long k = argc > 1 ? atol(argv[1]) : 1L << 20;
  long seg = k / np;                            /* 每段的元素个数，取 k 为 N 的倍数 */
  int next = (rank + 1) % np, prev = (rank - 1 + np) % np;
  double *grad = cc_alloc(k), *tmp = cc_alloc(seg);
  cc_init(grad, k, rank);

  cc_step = 0;
  for (int s = 0; s < np - 1; s++) {            /* 归约散播：收到一段就把它加进自己的那一段 */
    long send_idx = (rank - s + np) % np, recv_idx = (rank - s - 1 + np) % np;
    cc_sendrecv(grad + send_idx * seg, tmp, seg, next, prev);
    cc_add(grad + recv_idx * seg, tmp, seg);
    cc_step++;
  }
  for (int s = 0; s < np - 1; s++) {            /* 全收集：同样走 N-1 步，只搬不加 */
    long send_idx = (rank - s + 1 + np) % np, recv_idx = (rank - s + np) % np;
    cc_sendrecv(grad + send_idx * seg, grad + recv_idx * seg, seg, next, prev);
    cc_step++;
  }
  st.steps = 2 * (np - 1);

  int ok = cc_check(grad, k, 0, np);
  cc_report("ring", k, np, ok);
  free(grad); free(tmp);
  MPI_Finalize();
  return 0;
}
