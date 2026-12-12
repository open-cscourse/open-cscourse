#include "fx.h"
#include <math.h>
#include <string.h>

double fx_res(int f) { return ldexp(1.0, -f); }

double fx_max(int f) { return ldexp(2147483647.0, -f); }

int32_t fx_from(double x, int f) {
  double scaled = ldexp(x, f);
  /* nearbyint 按当前的舍入方向取整，默认方向正是向最近、平局取偶 */
  return (int32_t)nearbyint(scaled);
}

double fx_to(int32_t v, int f) { return ldexp((double)v, -f); }

void fx_add(fx_t *s, double x) {
  int32_t q = fx_from(x, s->f);
  if (q == 0 && x != 0.0)
    s->zero++;                       /* 这一项比半个分辨率还小，整个舍成了零 */
  int32_t sum;
  if (__builtin_add_overflow(s->acc, q, &sum)) {
    if (s->first_of == 0)
      s->first_of = -1;              /* 记下溢出，具体项号由调用方补上 */
    return;                          /* 溢出的那一项不再累加，累加器停在原处 */
  }
  s->acc = sum;
}

double fx_harmonic(int n, int f, fx_t *s) {
  memset(s, 0, sizeof *s);
  s->f = f;
  for (int i = 1; i <= n; i++) {
    int before = s->first_of;
    fx_add(s, 1.0 / i);
    if (before == 0 && s->first_of == -1)
      s->first_of = i;
  }
  return fx_to(s->acc, f);
}
