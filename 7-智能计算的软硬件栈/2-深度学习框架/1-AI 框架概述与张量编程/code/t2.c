// 第 2 步：不搬数据不等于不花代价。同一个按元素加法，操作数连续时与转置视图时各测一遍，
// 再把转置视图紧凑化之后重测，看搬一次数据能不能把差价赚回来。
#include "tensor.h"
#include <stdio.h>
#include <stdlib.h>

static double bench(const Tensor *a, const Tensor *b, Tensor *c, int rep, int flat) {
  double t0 = t_now();
  for (int k = 0; k < rep; k++) {
    if (flat) t_flat_add(a, b, c); else t_call(OP_ADD, a, b, c);
  }
  return (t_now() - t0) / rep * 1e3;          // 每遍的毫秒数
}

int main(int argc, char **argv) {
  t_boot();
  int n = argc > 1 ? atoi(argv[1]) : 2048;
  int rep = argc > 2 ? atoi(argv[2]) : 5;
  int shape[2] = { n, n };
  Tensor a = t_new(2, shape, F32, CPU), b = t_new(2, shape, F32, CPU);
  Tensor c = t_new(2, shape, F32, CPU);
  for (int i = 0; i < n; i++)
    for (int j = 0; j < n; j++) t_set(&a, i, j, (float)((i + j) % 7));

  Tensor aT = t_transpose(a, 0, 1);            // 一次不搬数据的转置
  double ms_contig = bench(&a, &b, &c, rep, 0);
  double ms_strided = bench(&aT, &b, &c, rep, 0);
  double t0 = t_now();
  Tensor ac = t_compact(&aT);                  // 把转置视图按逻辑顺序抄成连续的一块
  double ms_compact = (t_now() - t0) * 1e3;
  double ms_after = bench(&ac, &b, &c, rep, 0);
  double ms_flat = bench(&ac, &b, &c, rep, 1);

  int ok = t_is_contiguous(&ac) && ac.buf != aT.buf;
  for (int i = 0; i < n; i += 97)
    for (int j = 0; j < n; j += 89) if (t_get(&ac, i, j) != t_get(&aT, i, j)) ok = 0;

  printf("n=%d strided=%.1fms contig=%.1fms flat=%.1fms cache=%.1fx index=%.1fx"
         " compact=%.1fms payback=%.1f slow=%s copy_ok=%s\n",
         n, ms_strided, ms_contig, ms_flat, ms_strided / ms_contig, ms_after / ms_flat,
         ms_compact, ms_compact / (ms_strided - ms_flat),
         ms_strided > 2 * ms_contig ? "yes" : "no", ok ? "yes" : "no");
  return 0;
}
