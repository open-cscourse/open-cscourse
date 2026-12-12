// 各步共用的数据、参考结果与统计输出，与某一步的 .c 文件一起编译。
#include <stdlib.h>
#include "isa.h"

Stat st;
int hwloop;                      // 非零时假定循环控制由硬件承担
int vlmax = 8;                   // 只有第 4 步用得到：硬件一个向量寄存器装得下的元素个数

#define N 1003                   // 数组的长度，故意不取 4 或 8 的倍数

extern const char *step_name;
float dot(int n, const float *x, const float *y);

static float x[N], y[N];

int main(int argc, char **argv) {
  int skew = 0;
  for (int i = 1; i < argc; i++) {
    if (strcmp(argv[i], "order") == 0) skew = 1;      // 换一组相差很多个数量级的数据
    else if (strcmp(argv[i], "hwloop") == 0) hwloop = 1;
    else vlmax = atoi(argv[i]);
  }
  for (int i = 0; i < N; i++) {
    x[i] = skew ? (i == 0 ? 1e8f : 1.0f) : (float)(i % 7 + 1);
    y[i] = skew ? 1.0f : (float)(i % 5 + 1);
  }
  double ref = 0.0;
  for (int i = 0; i < N; i++) ref += (double)x[i] * (double)y[i];
  float r = dot(N, x, y);
  long n = total_insts();
  printf("step=%s n=%d vlmax=%d dot=%.0f ref=%.0f match=%d macs=%ld"
         " mem=%ld arith=%ld ctrl=%ld cfg=%ld insts=%ld inst/elem=%.3f"
         " chain=%ld cycles=%ld cyc/elem=%.3f\n",
         step_name, N, vlmax, (double)r, ref, r == (float)ref, st.macs,
         st.insts[C_MEM], st.insts[C_ARITH], st.insts[C_CTRL], st.insts[C_CFG],
         n, (double)n / N, st.chain, cycles(), (double)cycles() / N);
  return 0;
}
