/* 第 3 步：把通信藏进反向传播。反向传播从后往前算，靠后那几层的梯度先就绪，所以不必等
   整个反向结束才发。本程序把五种做法放在同一次运行里轮流测，每种取多次中的最小值，这样
   机器忙闲的起伏对各种做法的影响是一样的：
     mode 0  只算不通信，用来量出每步纯计算要多久
     mode 1  全部算完，再用一次阻塞的全归约把整份梯度发出去
     mode 2  每个张量的梯度一就绪就发一次阻塞的全归约，发的时候什么也不算
     mode 3  按 cap 字节装桶，但等反向结束才把各桶一起发出去，用来分离“分桶”与“重叠”
     mode 4  装满一桶就发起一次非阻塞全归约，再接着算前面的层
   最后用 8.1.2 的 α 与带宽算出藏不住的那一部分随桶数怎么变，并解出最优桶数。
   用法：mpirun -np N ./d3 <每进程批量> <重复次数> <α 微秒> <带宽 GB/s> */
#include "dp.h"

enum { MAXB = 256, NCAP = 8 };

typedef struct {
  int mode, nb, next, nreq;
  long start[MAXB], cnt[MAXB];
  int last[MAXB];
  MPI_Request req[MAXB];
  long calls;
} Hook;

static void hk_progress(Hook *h) {
  int idx[MAXB], done = 0;
  MPI_Status st[MAXB];
  if (h->nreq > 0) MPI_Testsome(h->nreq, h->req, &done, idx, st);
}

/* 某个张量的梯度就绪时调用。一桶里编号最小的那个张量到齐时，这一桶就可以发出去了。 */
static void on_ready(Net *m, int t, void *ctx) {
  Hook *h = ctx;
  if (h->mode == 2) {
    MPI_Allreduce(MPI_IN_PLACE, m->g + m->off[t], (int)m->len[t], MPI_DOUBLE, MPI_SUM,
                  MPI_COMM_WORLD);
    h->calls++;
  } else if (h->mode == 4 && h->next < h->nb && t == h->last[h->next]) {
    MPI_Iallreduce(MPI_IN_PLACE, m->g + h->start[h->next], (int)h->cnt[h->next],
                   MPI_DOUBLE, MPI_SUM, MPI_COMM_WORLD, &h->req[h->nreq++]);
    h->next++;
    h->calls++;
    hk_progress(h);                    /* 顺手推进一下还在途中的那几桶 */
  }
}

int main(int argc, char **argv) {
  int rank, np;
  MPI_Init(&argc, &argv);
  MPI_Comm_rank(MPI_COMM_WORLD, &rank);
  MPI_Comm_size(MPI_COMM_WORLD, &np);
  int b = argc > 1 ? atoi(argv[1]) : 4;
  int reps = argc > 2 ? atoi(argv[2]) : 15;
  Net m;
  net_init(&m, DP_NL, DP_W, b);
  const long caps[NCAP] = {32, 128, 256, 512, 1024, 2048, 4096, 16384};   /* 单位 KiB */
  const int ncfg = 3 + 2 * NCAP;
  double best[3 + 2 * NCAP], tail[3 + 2 * NCAP];
  long nc[3 + 2 * NCAP];
  int nbk[3 + 2 * NCAP];
  for (int c = 0; c < ncfg; c++) { best[c] = 1e18; tail[c] = 0.0; nc[c] = 0; nbk[c] = 0; }
  Hook h;
  for (int rep = 0; rep < reps; rep++)
    for (int c = 0; c < ncfg; c++) {
      int mode = c < 3 ? c : (c < 3 + NCAP ? 3 : 4);
      long cap = c < 3 ? 0 : caps[(c - 3) % NCAP] * 1024;
      memset(&h, 0, sizeof h);
      h.mode = mode;
      h.nb = cap ? net_buckets(&m, cap, h.start, h.cnt, h.last) : 0;
      net_feed(&m, (long)rep * np * b + (long)rank * b);
      net_zero(&m);
      MPI_Barrier(MPI_COMM_WORLD);
      double t0 = MPI_Wtime();
      net_step(&m, mode >= 2 ? on_ready : NULL, &h);
      double t1 = MPI_Wtime();
      if (mode == 1) {
        MPI_Allreduce(MPI_IN_PLACE, m.g, (int)m.n, MPI_DOUBLE, MPI_SUM, MPI_COMM_WORLD);
        h.calls = 1;
      } else if (mode == 3) {          /* 反向结束之后才一口气把各桶发出去 */
        for (int k = 0; k < h.nb; k++) {
          MPI_Iallreduce(MPI_IN_PLACE, m.g + h.start[k], (int)h.cnt[k], MPI_DOUBLE,
                         MPI_SUM, MPI_COMM_WORLD, &h.req[k]);
          h.calls++;
        }
        MPI_Waitall(h.nb, h.req, MPI_STATUSES_IGNORE);
      } else if (mode == 4) {
        MPI_Waitall(h.nreq, h.req, MPI_STATUSES_IGNORE);
      }
      double t2 = MPI_Wtime();
      net_update(&m, (long)np * b, 0.02);
      double tt = t2 - t0, lmax = 0.0;
      MPI_Allreduce(&tt, &lmax, 1, MPI_DOUBLE, MPI_MAX, MPI_COMM_WORLD);
      if (rep >= 2 && lmax < best[c]) { best[c] = lmax; tail[c] = t2 - t1; }
      nc[c] = h.calls;
      nbk[c] = mode == 2 ? m.nt : (mode <= 1 ? 1 : h.nb);
    }
  for (int c = 0; c < ncfg; c++) {
    double w = 0.0;
    MPI_Reduce(&tail[c], &w, 1, MPI_DOUBLE, MPI_MAX, 0, MPI_COMM_WORLD);
    if (rank == 0)
      printf("row mode=%d np=%d b=%d cap_kib=%ld buckets=%d calls=%ld step_ms=%.3f tail_ms=%.3f\n",
             c < 3 ? c : (c < 3 + NCAP ? 3 : 4), np, b,
             c < 3 ? 0L : caps[(c - 3) % NCAP], nbk[c], nc[c], best[c] * 1e3, w * 1e3);
  }
  /* 藏不住的那一部分：每桶各付一次 2(N-1)α 的延迟，最后一桶的传输也来不及藏，
     于是 T(B) = 2B(N-1)α + 2(N-1)/N·(K/B)·β，对 B 求导得 B* = sqrt(Kβ/(Nα))。 */
  double a = (argc > 3 ? atof(argv[3]) : 1.2) * 1e-6;
  double beta = 1.0 / ((argc > 4 ? atof(argv[4]) : 2.2) * 1e9);
  double K = (double)m.n * (double)sizeof(double);
  if (rank == 0)
    for (int n = 2; n <= 256; n *= 4) {
      printf("bopt np=%d bytes=%.0f bstar=%.2f bucket_kib=%.1f\n", n, K,
             sqrt(K * beta / (n * a)), K / sqrt(K * beta / (n * a)) / 1024.0);
      for (int B = 1; B <= 256; B *= 4)
        printf("bmodel np=%d buckets=%d visible_ms=%.3f\n", n, B,
               (2.0 * B * (n - 1) * a + 2.0 * (n - 1) / n * K / B * beta) * 1e3);
    }
  MPI_Finalize();
  return 0;
}
