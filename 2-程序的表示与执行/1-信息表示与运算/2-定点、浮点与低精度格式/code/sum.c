#include "sum.h"

float sum_naive(const float *a, long n) {
  float s = 0.0f;
  for (long i = 0; i < n; i++) s += a[i];
  return s;
}

float sum_reverse(const float *a, long n) {
  float s = 0.0f;
  for (long i = n - 1; i >= 0; i--) s += a[i];
  return s;
}

float sum_kahan(const float *a, long n) {
  float s = 0.0f, c = 0.0f;     /* c 记着上一次加法丢掉的那一点，下一次先还回去 */
  for (long i = 0; i < n; i++) {
    float y = a[i] - c;
    float t = s + y;            /* 这一步会把 y 的低位舍掉 */
    c = (t - s) - y;            /* t - s 是真正加进去的部分，减去 y 就是被舍掉的部分 */
    s = t;
  }
  return s;
}

float sum_block(const float *a, long n, long b) {
  float s = 0.0f;
  for (long i = 0; i < n; i += b) {
    float t = 0.0f;
    long end = i + b < n ? i + b : n;
    for (long j = i; j < end; j++) t += a[j];   /* 块内的部分和还小，吃不掉新项 */
    s += t;
  }
  return s;
}

double sum_exact(const float *a, long n) {
  double s = 0.0;
  for (long i = 0; i < n; i++) s += a[i];
  return s;
}

long harm_fill(float *a, long n) {
  for (long i = 1; i <= n; i++) a[i - 1] = 1.0f / (float)i;
  return n;
}

long harm_stall(long n) {
  float s = 0.0f;
  for (long i = 1; i <= n; i++) {
    float t = s + 1.0f / (float)i;
    if (t == s) return i;       /* 这一项加上去以后部分和一位也没变 */
    s = t;
  }
  return 0;
}
