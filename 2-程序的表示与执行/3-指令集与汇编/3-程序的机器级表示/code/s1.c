/* 第 1 步：条件、循环与 switch。同一组激活函数写成三种形式，数一数各自执行多少条指令。 */
#include <stdio.h>
#include "act.h"
#include "nn.h"
#include "trace.h"

/* 跑一次 fn(kind, v)，返回这次调用在 fn 里执行的指令条数 */
static long insns(int (*fn)(int, int), int kind, int v, int *out) {
  trace_begin((const void *)fn, 512);
  *out = fn(kind, v);
  return trace_end();
}

int main(void) {
  int v = -300, r;
  printf("v=%d\n", v);
  for (int k = 0; k < ACT_N; k++) {
    long a = insns(activate, k, v, &r);
    int rc;
    long c = insns(activate_chain, k, v, &rc);
    int rs;
    long s = insns(activate_sparse, sparse_kinds[k], v, &rs);
    printf("kind=%d r=%d switch=%ld chain=%ld sparse=%ld same=%d\n",
           k, r, a, c, s, r == rc && r == rs);
  }
  /* 连续标号那一版的调度段：一次比较、一次取表项、一次间接跳转 */
  int dummy;
  insns(activate, ACT_RELU, v, &dummy);
  printf("relu_profile:");
  for (long off = 0; off < 512; off++)
    if (trace_at(off) > 0) printf(" +%ld", off);
  printf("\n");
  /* 主线那个网络：内层循环的回跳分支跑了多少次，四次 ReLU 产生了几个分支 */
  int h[HID];
  trace_begin((const void *)layer1, 256);
  layer1(w1, b1, x0, h);
  long n = trace_end();
  printf("layer1_insns=%ld inner_jne=%ld outer_jne=%ld cmovs=%ld\n",
         n, trace_at(0x33), trace_at(0x54), trace_at(0x41));
  return 0;
}
