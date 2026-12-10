// 把分支改写成条件选择：统计数组中大于阈值 t 的元素之和。
#include <stdio.h>
#include <stdlib.h>

// 带分支的写法：数据没有规律时，这条分支有一半的概率预测错。
int sum_branch(const int *a, int n, int t) {
  int s = 0;
  for (int i = 0; i < n; i++)
    if (a[i] > t) s += a[i];
  return s;
}

// 谓词的写法：先算出条件，再用它生成全 0 或全 1 的掩码，把不该加的数变成 0。没有分支。
int sum_select(const int *a, int n, int t) {
  int s = 0;
  for (int i = 0; i < n; i++) {
    int mask = -(a[i] > t);                    // 条件成立时为 -1（全 1），否则为 0
    s += a[i] & mask;
  }
  return s;
}

int main(void) {
  int a[1000];
  srand(7);
  for (int i = 0; i < 1000; i++) a[i] = rand() % 100;
  for (int t = 0; t < 100; t += 7)
    if (sum_branch(a, 1000, t) != sum_select(a, 1000, t)) { puts("FAIL"); return 1; }
  puts("OK");
  return 0;
}
