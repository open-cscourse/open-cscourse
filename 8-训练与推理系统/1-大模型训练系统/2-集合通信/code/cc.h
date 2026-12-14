/* 本小节各步共用的部分：缓冲区的初始化与校验、把每条消息记下来的收发包装，
   以及把各进程的计数汇总到 0 号进程的打印函数。字节数一律按双精度数 8 字节算。 */
#ifndef CC_H
#define CC_H
#include <mpi.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { TAG = 7, ELEM = (int)sizeof(double), MAXSTEP = 32 };

typedef struct {
  long msgs;                 /* 本进程发出的消息条数 */
  long sent, recvd;          /* 本进程发出与收到的字节数 */
  long adds;                 /* 本进程做的浮点加法次数 */
  int steps;                 /* 本进程参与的通信轮数 */
  long per_step[MAXSTEP];    /* 第 s 轮里本进程发出的消息条数 */
} Stat;

static Stat st;
static int cc_step;                            /* 当前是第几轮，决定计数记到哪一格 */

static inline void cc_mark(long bytes_out, long bytes_in) {
  if (bytes_out > 0) {
    st.msgs++;
    st.sent += bytes_out;
    if (cc_step < MAXSTEP) st.per_step[cc_step]++;
  }
  st.recvd += bytes_in;
}

static inline void cc_send(const double *buf, long n, int dest) {
  MPI_Send(buf, (int)n, MPI_DOUBLE, dest, TAG, MPI_COMM_WORLD);
  cc_mark(n * ELEM, 0);
}

static inline void cc_recv(double *buf, long n, int src) {
  MPI_Recv(buf, (int)n, MPI_DOUBLE, src, TAG, MPI_COMM_WORLD, MPI_STATUS_IGNORE);
  cc_mark(0, n * ELEM);
}

/* 环形算法的一步：向后继发出一段，同时从前驱收下一段，两者不互相等待 */
static inline void cc_sendrecv(const double *out, double *in, long n, int to, int from) {
  MPI_Sendrecv(out, (int)n, MPI_DOUBLE, to, TAG, in, (int)n, MPI_DOUBLE, from, TAG,
               MPI_COMM_WORLD, MPI_STATUS_IGNORE);
  cc_mark(n * ELEM, n * ELEM);
}

static inline void cc_add(double *a, const double *b, long n) {
  for (long i = 0; i < n; i++) a[i] += b[i];
  st.adds += n;
}

/* 第 rank 个进程的第 i 个元素，取值与下标和进程号都有关，便于看出谁的数据丢了 */
static inline double cc_init_val(long i, int rank) { return (double)(rank + 1) * (double)(1 + i % 7); }
/* 所有进程求和之后第 i 个元素应有的值 */
static inline double cc_sum_val(long i, int np) { return (double)np * (np + 1) / 2 * (double)(1 + i % 7); }

static inline void cc_init(double *buf, long n, int rank) {
  for (long i = 0; i < n; i++) buf[i] = cc_init_val(i, rank);
}

static inline int cc_check(const double *buf, long n, long off, int np) {
  for (long i = 0; i < n; i++)
    if (buf[i] != cc_sum_val(off + i, np)) return 0;
  return 1;
}

static inline void *cc_alloc(long n) {
  void *p = calloc((size_t)n, ELEM);
  if (!p) { fprintf(stderr, "out of memory\n"); MPI_Abort(MPI_COMM_WORLD, 1); }
  return p;
}

/* 把各进程的计数汇总：总量取和，最忙的那个进程取最大值 */
static inline void cc_report(const char *name, long k, int np, int ok) {
  long tot_msgs = 0, tot_sent = 0, max_sent = 0, max_recvd = 0, max_msgs = 0, tot_adds = 0;
  int all_ok = 0, max_steps = 0;
  long per[MAXSTEP];
  MPI_Reduce(&st.msgs, &tot_msgs, 1, MPI_LONG, MPI_SUM, 0, MPI_COMM_WORLD);
  MPI_Reduce(&st.sent, &tot_sent, 1, MPI_LONG, MPI_SUM, 0, MPI_COMM_WORLD);
  MPI_Reduce(&st.msgs, &max_msgs, 1, MPI_LONG, MPI_MAX, 0, MPI_COMM_WORLD);
  MPI_Reduce(&st.sent, &max_sent, 1, MPI_LONG, MPI_MAX, 0, MPI_COMM_WORLD);
  MPI_Reduce(&st.recvd, &max_recvd, 1, MPI_LONG, MPI_MAX, 0, MPI_COMM_WORLD);
  MPI_Reduce(&st.adds, &tot_adds, 1, MPI_LONG, MPI_SUM, 0, MPI_COMM_WORLD);
  MPI_Reduce(&st.steps, &max_steps, 1, MPI_INT, MPI_MAX, 0, MPI_COMM_WORLD);
  MPI_Reduce(&ok, &all_ok, 1, MPI_INT, MPI_MIN, 0, MPI_COMM_WORLD);
  MPI_Reduce(st.per_step, per, MAXSTEP, MPI_LONG, MPI_SUM, 0, MPI_COMM_WORLD);
  int rank;
  MPI_Comm_rank(MPI_COMM_WORLD, &rank);
  if (rank != 0) return;
  printf("alg=%s np=%d k=%ld ok=%d msgs=%ld bytes=%ld busiest_msgs=%ld busiest_sent=%ld"
         " busiest_recvd=%ld adds=%ld steps=%d ratio=%.4f",
         name, np, k, all_ok, tot_msgs, tot_sent, max_msgs, max_sent, max_recvd,
         tot_adds, max_steps, (double)max_sent / (double)(k * ELEM));
  for (int s = 0; s < max_steps && s < MAXSTEP; s++) printf(" s%d=%ld", s, per[s]);
  printf("\n");
}
#endif
