/* 本小节各步共用的那个小模型：nl 层、每层宽 w 的全连接网络，最后一层线性，损失是平方误差。
   参数与梯度都存在一块扁平的缓冲区里，第 t 个张量占 [off[t], off[t]+len[t])，张量的排列次序是
   层 0 的权重、层 0 的偏置、层 1 的权重……与 PyTorch 里 Model.parameters() 的次序一致。
   反向传播按相反的次序产生梯度，每产生一个张量的梯度就调用一次回调，用来模拟梯度就绪的钩子。 */
#ifndef DP_H
#define DP_H
#include <mpi.h>
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

/* 本小节自始至终用同一个网络：64 层、每层宽 128，共 128 个参数张量、105.7 万个参数 */
enum { DP_NL = 64, DP_W = 128 };

typedef struct Net Net;
typedef void (*ready_fn)(Net *m, int t, void *ctx);

struct Net {
  int nl, w, nt, b;          /* 层数、每层宽度、张量个数、本进程一次处理的样本数 */
  long n;                    /* 参数总数 */
  long *off, *len;           /* 各张量在扁平缓冲区里的起点与长度 */
  double *p, *g;             /* 参数与梯度 */
  double *a, *z, *d0, *d1;   /* 各层的激活与线性输出，以及反向传播用的两块误差缓冲区 */
  double *x, *y;             /* 本进程这一批的输入与目标 */
};

static inline void *dp_alloc(long n) {
  void *q = calloc((size_t)n, sizeof(double));
  if (!q) { fprintf(stderr, "out of memory\n"); MPI_Abort(MPI_COMM_WORLD, 1); }
  return q;
}

/* 第 s 个样本的第 i 个输入与第 j 个目标，只由全局样本号决定，于是哪个进程拿到它都一样 */
static inline double dp_x(long s, int i) { return sin(0.01 * (double)(s * 37 + i)); }
static inline double dp_y(long s, int j) { return 0.5 * cos(0.013 * (double)(s * 11 + j)); }

static inline void net_init(Net *m, int nl, int w, int b) {
  m->nl = nl; m->w = w; m->b = b; m->nt = 2 * nl;
  m->off = malloc((size_t)m->nt * sizeof(long));
  m->len = malloc((size_t)m->nt * sizeof(long));
  long o = 0;
  for (int l = 0; l < nl; l++) {
    m->off[2 * l] = o;     m->len[2 * l] = (long)w * w; o += (long)w * w;
    m->off[2 * l + 1] = o; m->len[2 * l + 1] = w;       o += w;
  }
  m->n = o;
  m->p = dp_alloc(m->n);
  m->g = dp_alloc(m->n);
  m->a = dp_alloc((long)(nl + 1) * b * w);
  m->z = dp_alloc((long)nl * b * w);
  m->d0 = dp_alloc((long)b * w);
  m->d1 = dp_alloc((long)b * w);
  m->x = dp_alloc((long)b * w);
  m->y = dp_alloc((long)b * w);
  /* 参数的初值只由下标决定，各进程不必通信就已经一致 */
  for (long i = 0; i < m->n; i++) m->p[i] = 0.05 * sin(0.7 * (double)i + 1.3);
}

/* 把全局样本号 s0 起的 b 个样本装进本进程的输入缓冲区 */
static inline void net_feed(Net *m, long s0) {
  for (int s = 0; s < m->b; s++)
    for (int i = 0; i < m->w; i++) {
      m->x[(long)s * m->w + i] = dp_x(s0 + s, i);
      m->y[(long)s * m->w + i] = dp_y(s0 + s, i);
    }
}

/* 一次前向加反向，梯度在本批上求和而不求平均，返回这一批的损失之和。
   cb 不为空时，每个张量的梯度一算完就调用一次，次序是张量编号从大到小。 */
static inline double net_step(Net *m, ready_fn cb, void *ctx) {
  const int w = m->w, b = m->b, nl = m->nl;
  const long bw = (long)b * w;
  memcpy(m->a, m->x, (size_t)bw * sizeof(double));
  for (int l = 0; l < nl; l++) {                        /* 前向传播，逐层算出 z 再过激活函数 */
    const double *ai = m->a + (long)l * bw;
    double *zl = m->z + (long)l * bw, *ao = m->a + (long)(l + 1) * bw;
    const double *wt = m->p + m->off[2 * l], *bi = m->p + m->off[2 * l + 1];
    for (int s = 0; s < b; s++) {
      for (int j = 0; j < w; j++) zl[(long)s * w + j] = bi[j];
      for (int i = 0; i < w; i++) {
        double av = ai[(long)s * w + i];
        for (int j = 0; j < w; j++) zl[(long)s * w + j] += av * wt[(long)i * w + j];
      }
      for (int j = 0; j < w; j++) {
        double v = zl[(long)s * w + j];
        ao[(long)s * w + j] = (l + 1 < nl && v < 0.0) ? 0.0 : v;   /* 最后一层不过 ReLU */
      }
    }
  }
  double loss = 0.0;
  const double *out = m->a + (long)nl * bw;
  for (long i = 0; i < bw; i++) {
    double e = out[i] - m->y[i];
    m->d0[i] = e;                                       /* 平方误差对最后一层线性输出的导数 */
    loss += 0.5 * e * e;
  }
  double *dout = m->d0, *din = m->d1;
  for (int l = nl - 1; l >= 0; l--) {                   /* 反向传播从最后一层往前走 */
    const double *ai = m->a + (long)l * bw;
    const double *wt = m->p + m->off[2 * l];
    double *gw = m->g + m->off[2 * l], *gb = m->g + m->off[2 * l + 1];
    for (int s = 0; s < b; s++)
      for (int j = 0; j < w; j++) gb[j] += dout[(long)s * w + j];
    if (cb) cb(m, 2 * l + 1, ctx);                      /* 偏置的梯度先就绪 */
    for (int s = 0; s < b; s++)
      for (int i = 0; i < w; i++) {
        double av = ai[(long)s * w + i];
        for (int j = 0; j < w; j++) gw[(long)i * w + j] += av * dout[(long)s * w + j];
      }
    if (cb) cb(m, 2 * l, ctx);                          /* 再是权重的梯度 */
    if (l > 0) {                                        /* 把误差传给前一层，并乘上 ReLU 的导数 */
      const double *zp = m->z + (long)(l - 1) * bw;
      for (int s = 0; s < b; s++)
        for (int i = 0; i < w; i++) {
          double acc = 0.0;
          for (int j = 0; j < w; j++) acc += dout[(long)s * w + j] * wt[(long)i * w + j];
          din[(long)s * w + i] = (zp[(long)s * w + i] < 0.0) ? 0.0 : acc;
        }
      double *t = dout; dout = din; din = t;
    }
  }
  return loss;
}

/* 这一步的浮点运算次数，按每次乘加算两次 */
static inline double net_flops(const Net *m) {
  return 6.0 * m->nl * m->b * (double)m->w * m->w;
}

static inline void net_zero(Net *m) { memset(m->g, 0, (size_t)m->n * sizeof(double)); }

/* 用求和得到的梯度除以全局批量，再做一步最简单的梯度下降 */
static inline void net_update(Net *m, long gbs, double lr) {
  double s = lr / (double)gbs;
  for (long i = 0; i < m->n; i++) m->p[i] -= s * m->g[i];
}

/* 按 cap 字节的容量，沿张量编号从大到小装桶。桶在扁平缓冲区里是连续的一段，
   因为张量编号从大到小正是反向传播产生梯度的次序。返回桶数。 */
static inline int net_buckets(const Net *m, long cap, long *bs, long *bn, int *last) {
  int nb = 0;
  long i = m->nt - 1;
  while (i >= 0) {
    long hi = m->off[i] + m->len[i], tot = 0;
    while (i >= 0 && (tot == 0 || (tot + m->len[i]) * (long)sizeof(double) <= cap)) {
      tot += m->len[i]; i--;
    }
    bs[nb] = hi - tot; bn[nb] = tot; last[nb] = (int)(i + 1); nb++;
  }
  return nb;
}
#endif
