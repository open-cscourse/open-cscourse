/* 第 0 步：所有进程把自己的梯度发给 0 号进程，由它加完再逐个发回。
   用法：mpirun -np <N> ./r0 [元素个数] */
#include "cc.h"

int main(int argc, char **argv) {
  MPI_Init(&argc, &argv);
  int rank, np;
  MPI_Comm_rank(MPI_COMM_WORLD, &rank);
  MPI_Comm_size(MPI_COMM_WORLD, &np);
  long k = argc > 1 ? atol(argv[1]) : 1L << 20;
  double *grad = cc_alloc(k), *tmp = cc_alloc(k);
  cc_init(grad, k, rank);

  if (rank == 0) {
    cc_step = 0;
    for (int r = 1; r < np; r++) {            /* 0 号进程逐个收下，收一个加一个 */
      cc_recv(tmp, k, r);
      cc_add(grad, tmp, k);
    }
    cc_step = 1;
    for (int r = 1; r < np; r++) cc_send(grad, k, r);   /* 再把结果逐个发回去 */
  } else {
    cc_step = 0;
    cc_send(grad, k, 0);
    cc_step = 1;
    cc_recv(grad, k, 0);
  }
  st.steps = 2;

  int ok = cc_check(grad, k, 0, np);
  cc_report("naive", k, np, ok);
  free(grad); free(tmp);
  MPI_Finalize();
  return 0;
}
