/* 第 4 步：消息传递。编译 mpicc -O2，运行 mpirun --oversubscribe -np <n> ./v4。
   几个进程各有自己的地址空间，样本数组因此不是一份而是每个进程一段，
   部分和也在各自的地址空间里，要汇总就必须显式地搬过去。*/
#include "vec.h"
#include <mpi.h>

#define COMM_REPS 2000                           /* 一次通信太快，重复这么多次再平均 */

int main(int argc, char **argv) {
  MPI_Init(&argc, &argv);
  int rank, np;
  MPI_Comm_rank(MPI_COMM_WORLD, &rank);          /* 本进程的编号 */
  MPI_Comm_size(MPI_COMM_WORLD, &np);            /* 通信子里一共几个进程 */

  long lo = NS / np * rank, hi = rank == np - 1 ? NS : lo + NS / np;
  double *a = malloc((size_t)(hi - lo) * sizeof(double)), h = 0.5 / (double)NS;
  if (!a) MPI_Abort(MPI_COMM_WORLD, 2);
  for (long i = lo; i < hi; i++) a[i - lo] = ((double)i + 0.5) * h;

  double best = 1e9, local = 0, total = 0, t0 = 0;
  for (int r = 0; r < ROUNDS; r++) {
    MPI_Barrier(MPI_COMM_WORLD);                 /* 各进程对齐到同一起跑线 */
    t0 = MPI_Wtime();
    local = 0;
    for (long i = 0; i < hi - lo; i++) local += horner(a[i]);
    double t = MPI_Wtime() - t0;
    if (t < best) best = t;
  }

  /* 办法一：集合操作。每个进程交出一个数，根进程收到的是按 MPI_SUM 合并的结果 */
  t0 = MPI_Wtime();
  for (int r = 0; r < COMM_REPS; r++)
    MPI_Reduce(&local, &total, 1, MPI_DOUBLE, MPI_SUM, 0, MPI_COMM_WORLD);
  double t_red = (MPI_Wtime() - t0) / COMM_REPS;

  /* 办法二：点对点。各进程把自己那个数发给 0 号，0 号按编号顺序逐个接收 */
  double p2p = 0;
  t0 = MPI_Wtime();
  for (int r = 0; r < COMM_REPS; r++) {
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
  }
  double t_p2p = (MPI_Wtime() - t0) / COMM_REPS;

  double slowest = 0;
  MPI_Reduce(&best, &slowest, 1, MPI_DOUBLE, MPI_MAX, 0, MPI_COMM_WORLD);
  if (rank == 0)
    printf("np=%d compute=%.5f slowest=%.5f reduce_us=%.2f p2p_us=%.2f val=%.14f p2p_val=%.14f\n",
           np, best, slowest, t_red * 1e6, t_p2p * 1e6, total * STEP, p2p * STEP);
  free(a);
  MPI_Finalize();
  return 0;
}
