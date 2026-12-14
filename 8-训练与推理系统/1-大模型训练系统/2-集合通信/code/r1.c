/* 第 1 步：二项树归约到 0 号进程，再沿同一棵树广播回去。
   用法：mpirun -np <N> ./r1 [元素个数] */
#include "cc.h"

int main(int argc, char **argv) {
  MPI_Init(&argc, &argv);
  int rank, np;
  MPI_Comm_rank(MPI_COMM_WORLD, &rank);
  MPI_Comm_size(MPI_COMM_WORLD, &np);
  long k = argc > 1 ? atol(argv[1]) : 1L << 20;
  double *grad = cc_alloc(k), *tmp = cc_alloc(k);
  cc_init(grad, k, rank);

  int depth = 0;
  for (int m = 1; m < np; m <<= 1) depth++;      /* 树高，即 log2(N) 向上取整 */
  cc_step = 0;
  for (int mask = 1; mask < np; mask <<= 1) {    /* 自底向上归约，每轮配对的距离翻倍 */
    if (rank & mask) { cc_send(grad, k, rank - mask); break; }
    if (rank + mask < np) { cc_recv(tmp, k, rank + mask); cc_add(grad, tmp, k); }
    cc_step++;
  }
  cc_step = depth;
  for (int mask = 1 << (depth - 1); mask >= 1; mask >>= 1) {   /* 自顶向下广播 */
    if (rank % (mask << 1) == 0 && rank + mask < np) cc_send(grad, k, rank + mask);
    else if (rank % (mask << 1) == mask) { cc_recv(grad, k, rank - mask); }
    cc_step++;
  }
  st.steps = 2 * depth;

  int ok = cc_check(grad, k, 0, np);
  cc_report("tree", k, np, ok);
  free(grad); free(tmp);
  MPI_Finalize();
  return 0;
}
