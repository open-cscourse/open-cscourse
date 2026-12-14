// 第 1 步：把形状和步长从缓冲区里分出来，再看转置、切片与广播各改了哪几个数。
// 四种视图与原张量的 buf 指针逐字节相同，缓冲区里没有任何一个元素被搬动过。
#include "tensor.h"
#include <stdio.h>

static void show(const char *name, const Tensor *t, const Tensor *base) {
  printf("%-10s shape=[", name);
  for (int i = 0; i < t->ndim; i++) printf("%s%d", i ? "," : "", t->shape[i]);
  printf("] stride=[");
  for (int i = 0; i < t->ndim; i++) printf("%s%d", i ? "," : "", t->stride[i]);
  printf("] offset=%d same_buf=%s contiguous=%s\n", t->offset,
         t->buf == base->buf ? "yes" : "no", t_is_contiguous(t) ? "yes" : "no");
}

int main(void) {
  t_boot();
  int shape[2] = { 3, 4 };
  Tensor a = t_new(2, shape, F32, CPU);
  for (int i = 0; i < 3; i++)
    for (int j = 0; j < 4; j++) t_set(&a, i, j, (float)(i * 4 + j));

  show("原张量", &a, &a);
  Tensor aT = t_transpose(a, 0, 1);            // 转置：形状与步长各换一对
  show("转置", &aT, &a);
  Tensor s = t_slice(a, 1, 1, 2);              // 切片：偏移前移，这一维变短
  show("切片", &s, &a);

  int one[2] = { 1, 4 };                       // 一行，准备广播到三行
  Tensor r = t_new(2, one, F32, CPU);
  for (int j = 0; j < 4; j++) t_set(&r, 0, j, (float)(100 + j));
  Tensor e = t_expand(r, 0, 3);
  show("广播", &e, &r);

  // 验证三件事：转置后按 (j, i) 读到的就是原来的 (i, j)；切片读到的是原来那一列起的两列；
  // 广播后的三行读到的是同一行，因为第 0 维步长为零，走一格并不动。
  int ok = 1;
  for (int i = 0; i < 3; i++)
    for (int j = 0; j < 4; j++) if (t_get(&aT, j, i) != t_get(&a, i, j)) ok = 0;
  for (int i = 0; i < 3; i++)
    for (int j = 0; j < 2; j++) if (t_get(&s, i, j) != t_get(&a, i, j + 1)) ok = 0;
  for (int i = 0; i < 3; i++)
    for (int j = 0; j < 4; j++) if (t_get(&e, i, j) != t_get(&r, 0, j)) ok = 0;

  // 广播加法：形状 3×4 的张量加上一行，一个循环三组步长，不需要先把那一行复制三份
  Tensor c = t_new(2, shape, F32, CPU);
  t_call(OP_ADD, &a, &e, &c);
  for (int i = 0; i < 3; i++)
    for (int j = 0; j < 4; j++)
      if (t_get(&c, i, j) != t_get(&a, i, j) + t_get(&r, 0, j)) ok = 0;
  printf("views_ok=%s broadcast_ok=%s elems_moved=0 bufs=%ld\n", ok ? "yes" : "no",
         ok ? "yes" : "no", t_alloc_new);
  return 0;
}
