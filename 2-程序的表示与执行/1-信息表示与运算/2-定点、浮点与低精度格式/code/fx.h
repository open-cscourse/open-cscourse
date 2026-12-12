/* 定点数：用一个 32 位带符号整数 v 代表实数 v / 2^f，f 是约定好的小数位数。 */
#ifndef FX_H
#define FX_H
#include <stdint.h>

typedef struct {
  int f;            /* 小数位数，也就是小数点右边有几位 */
  long zero;        /* 被舍入成零的项数 */
  int first_of;     /* 第一次溢出发生在第几项，没溢出时为 0 */
  int32_t acc;      /* 累加器 */
} fx_t;

double fx_res(int f);                 /* 分辨率，也就是相邻两个可表示值的间距 */
double fx_max(int f);                 /* 能表示的最大正数 */
int32_t fx_from(double x, int f);     /* 把实数舍入成定点数，按向最近、平局取偶 */
double fx_to(int32_t v, int f);       /* 把定点数还原成实数 */
void fx_add(fx_t *s, double x);       /* 把 x 转成定点数再加进累加器，顺便记下溢出与下溢 */
double fx_harmonic(int n, int f, fx_t *s);   /* 用定点数累加 1/1 到 1/n */

#endif
