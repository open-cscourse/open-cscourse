/* 同一组数的几种求和次序。全部用单精度累加，参考值用双精度算。 */
#ifndef SUM_H
#define SUM_H

float sum_naive(const float *a, long n);      /* 从前往后依次累加 */
float sum_reverse(const float *a, long n);    /* 从后往前依次累加 */
float sum_kahan(const float *a, long n);      /* Kahan 补偿求和 */
float sum_block(const float *a, long n, long b);  /* 每 b 项先各自求和，再把块和加起来 */
double sum_exact(const float *a, long n);     /* 双精度参考值 */

/* 把 1/1 到 1/n 写进 a，并返回第一项小到加不进当前部分和的项号 */
long harm_fill(float *a, long n);
long harm_stall(long n);

#endif
