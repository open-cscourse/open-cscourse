/* 第 5 步：深度学习的低精度格式。同一组数在各格式下的表示误差与可表示范围，
   以及块浮点怎样用一个共享指数把范围补回来。 */
#include "mf.h"
#include <math.h>
#include <stdio.h>

#define K 1024                  /* 取 1/1 到 1/1024 这 1024 个数，正好是 32 个 MX 块 */

static double v[K];

/* 把整组数按格式 f 舍入一遍，报告最大相对误差、被舍成零的个数和求和的结果 */
static void survey(const char *tag, mf_t f) {
  double worst = 0.0, s = 0.0, ref = 0.0;
  int zero = 0;
  for (int i = 0; i < K; i++) {
    double q = mf_q(f, v[i]);
    if (q == 0.0) zero++; else worst = fmax(worst, fabs(q - v[i]) / fabs(v[i]));
    s += q;
    ref += v[i];
  }
  printf("%s %s max=%.6g minnorm=%.4g minsub=%.4g eps=%.4g worst=%.4f zero=%d sum=%.6f ref=%.6f\n",
         tag, f.name, mf_maxval(f), mf_minnorm(f), mf_minsub(f), ldexp(1.0, -f.m),
         worst, zero, s, ref);
}

/* 同一组数按 MX 的规则分块量化，每块 MX_K 个元素共享一个 2 的幂 */
static void survey_mx(const char *tag, mf_t f) {
  double worst = 0.0, s = 0.0;
  int zero = 0, e0 = 0, e1 = 0;
  for (int b = 0; b < K / MX_K; b++) {
    mx_t blk;
    mx_quant(f, v + b * MX_K, MX_K, &blk);
    if (b == 0) e0 = blk.exp;
    if (b == 1) e1 = blk.exp;
    for (int i = 0; i < MX_K; i++) {
      double q = mx_get(f, &blk, i);
      if (q == 0.0) zero++; else worst = fmax(worst, fabs(q - v[b * MX_K + i]) / fabs(v[b * MX_K + i]));
      s += q;
    }
  }
  printf("%s MX%s bits=%.2f exp0=%d exp1=%d worst=%.4f zero=%d sum=%.6f\n",
         tag, f.name, f.e + f.m + 1 + 8.0 / MX_K, e0, e1, worst, zero, s);
}

int main(void) {
  for (int i = 0; i < K; i++) v[i] = 1.0 / (i + 1);

  /* 先验证这套软件实现与硬件的半精度逐位一致，再拿它去量硬件不直接支持的那些格式。
     取遍每一对相邻的半精度数，在区间内取四个探针，其中一个正好落在中点上，专查平局取偶。 */
  int bad = 0, tested = 0;
  for (int c = 0; c < mf_maxcode(MF_FP16); c++) {
    double lo = mf_decode(MF_FP16, c), hi = mf_decode(MF_FP16, c + 1);
    double probe[] = {lo, lo + (hi - lo) * 0.25, (lo + hi) / 2, lo + (hi - lo) * 0.75};
    for (unsigned k = 0; k < 4; k++)
      for (int sgn = 1; sgn >= -1; sgn -= 2) {
        double x = sgn * probe[k];
        tested++;
        if (mf_q(MF_FP16, x) != (double)(_Float16)x) bad++;
      }
  }
  printf("fp16check tested=%d bad=%d\n", tested, bad);
  /* BF16 的位布局就是 FP32 的高 16 位，所以 FP32 转 BF16 只是把低 16 位舍掉 */
  union { float f; unsigned u; } a = {(float)(1.0 / 3.0)}, b = {(float)mf_q(MF_BF16, 1.0 / 3.0)};
  printf("bf16 fp32=%#x bf16=%#x high=%#x\n", a.u, b.u, b.u >> 16);

  survey("fmt", MF_FP32);
  survey("fmt", MF_TF32);
  survey("fmt", MF_FP16);
  survey("fmt", MF_BF16);
  survey("fmt", MF_E5M2);
  survey("fmt", MF_E4M3);
  survey("fmt", MF_E3M2);
  survey("fmt", MF_E2M3);
  survey("fmt", MF_E2M1);
  survey_mx("blk", MF_E4M3);
  survey_mx("blk", MF_E2M1);
  return 0;
}
