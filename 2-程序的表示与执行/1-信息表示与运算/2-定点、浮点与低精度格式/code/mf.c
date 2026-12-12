#include "mf.h"
#include <math.h>

/* resv 按各自的规范填：IEEE 的格式把阶码最高一档整档留给无穷与非数，所以是 2^m 个编码；
   OCP 的 E4M3 只留 S.1111.111 一个编码给非数，所以是 1 个；FP6 与 FP4 一个也不留。 */
const mf_t MF_FP32 = {"FP32", 8, 23, 1 << 23};
const mf_t MF_TF32 = {"TF32", 8, 10, 1 << 10};
const mf_t MF_FP16 = {"FP16", 5, 10, 1 << 10};
const mf_t MF_BF16 = {"BF16", 8, 7, 1 << 7};
const mf_t MF_E5M2 = {"E5M2", 5, 2, 1 << 2};
const mf_t MF_E4M3 = {"E4M3", 4, 3, 1};
const mf_t MF_E3M2 = {"E3M2", 3, 2, 0};
const mf_t MF_E2M3 = {"E2M3", 2, 3, 0};
const mf_t MF_E2M1 = {"E2M1", 2, 1, 0};

int mf_bias(mf_t f) { return (1 << (f.e - 1)) - 1; }

int mf_maxcode(mf_t f) { return (1 << (f.e + f.m)) - f.resv - 1; }

int mf_emax(mf_t f) { return (mf_maxcode(f) >> f.m) - mf_bias(f); }

double mf_decode(mf_t f, int code) {
  int E = code >> f.m, M = code & ((1 << f.m) - 1);
  if (E == 0)
    return ldexp((double)M, 1 - mf_bias(f) - f.m);          /* 非规格化数，首位是 0 */
  return ldexp((double)((1 << f.m) | M), E - mf_bias(f) - f.m);  /* 规格化数，首位是 1 */
}

int mf_encode(mf_t f, double a) {
  int top = mf_maxcode(f);
  /* 先二分找出不超过 a 的最大编码。mf_decode 对编码单调递增，所以二分是对的。 */
  int lo = 0, hi = top;
  while (lo < hi) {
    int mid = lo + (hi - lo + 1) / 2;
    if (mf_decode(f, mid) <= a) lo = mid; else hi = mid - 1;
  }
  if (lo == top)
    return top;                                   /* 超出最大规格化值，按 OCP 的饱和方式处理 */
  double d0 = a - mf_decode(f, lo), d1 = mf_decode(f, lo + 1) - a;
  if (d1 < d0) return lo + 1;
  if (d0 < d1) return lo;
  return (lo & 1) ? lo + 1 : lo;                  /* 正好在中间，取尾数末位为偶的那一个 */
}

double mf_q(mf_t f, double x) {
  double a = fabs(x), r = mf_decode(f, mf_encode(f, a));
  return x < 0 ? -r : r;
}

double mf_maxval(mf_t f) { return mf_decode(f, mf_maxcode(f)); }
double mf_minnorm(mf_t f) { return mf_decode(f, 1 << f.m); }
double mf_minsub(mf_t f) { return mf_decode(f, 1); }

/* OCP 规定共享缩放因子取“不超过块内最大绝对值的最大 2 的幂”，除以“元素格式能表示的
   最大 2 的幂”，于是块内最大的那个元素正好落在元素格式的最高一档上。 */
void mx_quant(mf_t f, const double *v, int k, mx_t *b) {
  double amax = 0.0;
  for (int i = 0; i < k; i++)
    if (fabs(v[i]) > amax) amax = fabs(v[i]);
  b->exp = amax > 0.0 ? (int)floor(log2(amax)) - mf_emax(f) : -127;
  if (b->exp < -127) b->exp = -127;               /* 缩放因子是 E8M0，指数只能落在 -127 到 127 */
  if (b->exp > 127) b->exp = 127;
  double x = ldexp(1.0, b->exp);
  for (int i = 0; i < k; i++) {
    int code = mf_encode(f, fabs(v[i]) / x);
    b->code[i] = (v[i] < 0 ? (1 << (f.e + f.m)) : 0) | code;
  }
}

double mx_get(mf_t f, const mx_t *b, int i) {
  int sign = b->code[i] >> (f.e + f.m);
  double r = ldexp(mf_decode(f, b->code[i] & ((1 << (f.e + f.m)) - 1)), b->exp);
  return sign ? -r : r;
}
