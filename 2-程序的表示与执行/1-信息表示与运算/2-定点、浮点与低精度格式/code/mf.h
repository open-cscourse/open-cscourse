/* 窄浮点格式与 MX 块浮点。格式只由三个参数刻画，所以一套代码管住全部格式。 */
#ifndef MF_H
#define MF_H

typedef struct {
  const char *name;
  int e;      /* 阶码位数 */
  int m;      /* 尾数位数，也就是显式存下来的那几位 */
  int resv;   /* 位模式最高端留给无穷与非数的编码个数，按各自规范填 */
} mf_t;

extern const mf_t MF_FP32, MF_TF32, MF_FP16, MF_BF16, MF_E5M2, MF_E4M3, MF_E3M2, MF_E2M3, MF_E2M1;

int mf_bias(mf_t f);            /* 阶码的偏移量，一律是 2^(e-1) - 1 */
int mf_emax(mf_t f);            /* 最大规格化数的阶，也就是无偏阶码的上界 */
int mf_maxcode(mf_t f);         /* 最大规格化数的编码，把符号位去掉以后的那一半 */
double mf_decode(mf_t f, int code);   /* 把一个去掉符号位的编码还原成实数 */
int mf_encode(mf_t f, double a);      /* 把一个非负实数舍入成编码，超出上界时饱和 */
double mf_q(mf_t f, double x);        /* 把 x 舍入到该格式能表示的值，再还原成双精度 */
double mf_maxval(mf_t f);             /* 最大规格化数 */
double mf_minnorm(mf_t f);            /* 最小正规格化数 */
double mf_minsub(mf_t f);             /* 最小正非规格化数 */

#define MX_K 32                 /* OCP MX v1.0 规定的块大小 */
typedef struct {
  int exp;                      /* 共享缩放因子的无偏指数，缩放因子就是 2 的这个幂 */
  int code[MX_K];               /* 每个元素的完整编码，符号位在最高位 */
} mx_t;

void mx_quant(mf_t f, const double *v, int k, mx_t *b);   /* 按 OCP 的算法量化一块 */
double mx_get(mf_t f, const mx_t *b, int i);              /* 还原块里的第 i 个值 */

#endif
