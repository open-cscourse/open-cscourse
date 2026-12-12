# 定点、浮点与低精度格式

## 小数点的位置写在约定里

<!-- 大纲 定点数与 IEEE 754 浮点格式 -->

::: {.并排 left=56%}
![](fig/fixed.svg){width=100%}

```c
void fx_add(fx_t *s, double x) {
  int32_t q = fx_from(x, s->f);
  if (q == 0 && x != 0.0)
    s->zero++;
  int32_t sum;
  if (__builtin_add_overflow(s->acc, q, &sum)) {
    if (s->first_of == 0)
      s->first_of = -1;
    return;
  }
  s->acc = sum;
}
```
:::

分辨率与范围由小数点的位置一刀切地决定。累加 $1/1$ 到 $1/10^7$，Q1.30 第 4 项就溢出，Q15.16 有 9868929 项被舍成零。

## 让每个数自己带着小数点的位置

::: {.并排 left=56%}
![](fig/float.svg){width=100%}

```c
static double rebuild(float x) {
  uint32_t u = f32_bits(x);
  int S = (int)(u >> 31), E = (int)((u >> 23) & 0xff);
  uint32_t T = u & 0x7fffff;
  double m = (E == 0 ? 0.0 : 1.0) + ldexp((double)T, -23);
  int e = (E == 0 ? 1 : E) - 127;
  return (S ? -1.0 : 1.0) * ldexp(m, e);
}
```
:::

阶码字段减去偏移 127 才是真正的阶，尾数字段补上不存的首位 1 才是有效数字。按公式重算 `1.0f / 3.0f`，与硬件逐位相同。

## 相邻两个浮点数隔多远

::: {.并排 left=58%}
![](fig/gap.svg){width=100%}

```c
long harm_stall(long n) {
  float s = 0.0f;
  for (long i = 1; i <= n; i++) {
    float t = s + 1.0f / (float)i;
    if (t == s) return i;
    s = t;
  }
  return 0;
}
```
:::

浮点的相对间距恒为 $2^{-23}$，绝对间距随指数翻番。实测累加在第 $2^{21}$ 项上停住，后面近八百万项一项也加不进去。

## 每一步运算都要舍入一次

<!-- 大纲 浮点运算、舍入与误差 -->

::: 上下
![](fig/round.svg){width=58%}

```c
  static const int modes[] = {FE_TONEAREST, FE_TOWARDZERO, FE_UPWARD, FE_DOWNWARD};
  static const char *mn[] = {"roundTiesToEven", "roundTowardZero",
                             "roundTowardPositive", "roundTowardNegative"};
  for (unsigned k = 0; k < 4; k++) {
    fesetround(modes[k]);
    float s = sum_naive(a, N);
    fesetround(FE_TONEAREST);
    printf("%s sum=%.6f\n", mn[k], (double)s);
  }
```
:::

有向舍入的误差永远同号，一千万次加法堆下来，向正无穷那一版几乎把结果翻了一倍。平局取偶让误差有正有负，大体抵消。

## 误差是怎么攒起来的

::: {.并排 left=58%}
![](fig/kahan.svg){width=100%}

```c
float sum_kahan(const float *a, long n) {
  float s = 0.0f, c = 0.0f;
  for (long i = 0; i < n; i++) {
    float y = a[i] - c;
    float t = s + y;
    c = (t - s) - y;
    s = t;
  }
  return s;
}
```
:::

同一组数、同一种格式，换次序与记账能让相对误差从 $7.7\times10^{-2}$ 降到 $5.0\times10^{-8}$，后者已经到了单精度的分辨极限。

## 阶码的两个保留档位

<!-- 大纲 浮点的特殊值 -->

::: {.并排 left=58%}
![](fig/special.svg){width=100%}

```c
const char *f32_kind(float x) {
  uint32_t u = f32_bits(x);
  uint32_t e = (u >> 23) & 0xff, t = u & 0x7fffff;
  if (e == 0xff)
    return t == 0 ? "无穷" : "非数";
  if (e == 0)
    return t == 0 ? "零" : "非规格化数";
  return "规格化数";
}
```
:::

非规格化数把零附近的空隙填满，于是 `x == y` 与 `x - y == 0` 等价。实测打开冲零位以后，两个数不等而相减得零。

## 位宽砍到一半、四分之一

<!-- 大纲 深度学习低精度格式 -->

::: {.并排 left=54%}
![](fig/fmt.svg){width=100%}

```c
double mf_decode(mf_t f, int code) {
  int E = code >> f.m, M = code & ((1 << f.m) - 1);
  if (E == 0)
    return ldexp((double)M, 1 - mf_bias(f) - f.m);
  return ldexp((double)((1 << f.m) | M), E - mf_bias(f) - f.m);
}
```
:::

阶码位数决定范围，尾数位数决定精度。这套参数化的编解码与硬件 `_Float16` 在 253944 个取值上逐位相同，可以拿去量别的格式。

## 一组数共用一个指数

::: {.并排 left=54%}
![](fig/mx.svg){width=100%}

```c
  b->exp = amax > 0.0 ? (int)floor(log2(amax)) - mf_emax(f) : -127;
  if (b->exp < -127) b->exp = -127;
  if (b->exp > 127) b->exp = 127;
  double x = ldexp(1.0, b->exp);
  for (int i = 0; i < k; i++) {
    int code = mf_encode(f, fabs(v[i]) / x);
    b->code[i] = (v[i] < 0 ? (1 << (f.e + f.m)) : 0) | code;
  }
```
:::

每 32 个元素共享一个 E8M0 指数，等效位宽只多 0.25 比特。实测 MXFP4 被舍成零的个数从 1021 降到 17。
