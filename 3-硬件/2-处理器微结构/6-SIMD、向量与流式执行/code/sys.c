#include <stdio.h>

#define N 4

typedef struct { int v, ok; } Wire;  // 一个寄存器里的数据，ok 为 0 表示这一拍里没有有效数据（空泡）

static int A[N][N], B[N][N], C[N][N];
static Wire a[N][N], b[N][N];        // 处理单元 (i,j) 的两个输入寄存器

// 第 t 拍，第 i 行左边界送入 A[i][t-i]，第 j 列上边界送入 B[t-j][j]，其余时刻是空泡。
static Wire feed_a(int i, int t) {
  int k = t - i;
  Wire w = {0, 0};
  if (k >= 0 && k < N) { w.v = A[i][k]; w.ok = 1; }
  return w;
}
static Wire feed_b(int j, int t) {
  int k = t - j;
  Wire w = {0, 0};
  if (k >= 0 && k < N) { w.v = B[k][j]; w.ok = 1; }
  return w;
}

// 逐拍运行，返回总拍数。每一拍打印各处理单元此刻看到的一对操作数。
int run(void) {
  for (int i = 0; i < N; i++) a[i][0] = feed_a(i, 0);
  for (int j = 0; j < N; j++) b[0][j] = feed_b(j, 0);
  int t = 0;
  for (;; t++) {
    int active = 0;
    for (int i = 0; i < N; i++)
      for (int j = 0; j < N; j++)
        if (a[i][j].ok && b[i][j].ok) { C[i][j] += a[i][j].v * b[i][j].v; active++; }
    if (active == 0) break;          // 阵列里已经没有有效数据，计算结束
    printf("cycle %d: active=%d\n", t, active);
    for (int i = 0; i < N; i++) {
      for (int j = 0; j < N; j++)
        if (a[i][j].ok && b[i][j].ok) printf(" %3d*%-3d", a[i][j].v, b[i][j].v);
        else printf("    .   ");
      printf("\n");
    }
    // 时钟沿：A 的数据向右移一格，B 的数据向下移一格，边界送入下一拍的数据。
    Wire na[N][N], nb[N][N];
    for (int i = 0; i < N; i++)
      for (int j = 0; j < N; j++) {
        na[i][j] = j == 0 ? feed_a(i, t + 1) : a[i][j - 1];
        nb[i][j] = i == 0 ? feed_b(j, t + 1) : b[i - 1][j];
      }
    for (int i = 0; i < N; i++)
      for (int j = 0; j < N; j++) { a[i][j] = na[i][j]; b[i][j] = nb[i][j]; }
  }
  return t;
}

int main(void) {
  for (int i = 0; i < N; i++)
    for (int j = 0; j < N; j++) { A[i][j] = i + 2 * j + 1; B[i][j] = 3 * i - j + 2; }
  int cycles = run();
  printf("cycles=%d\n", cycles);
  printf("C=");
  for (int i = 0; i < N; i++)
    for (int j = 0; j < N; j++) printf(" %d", C[i][j]);
  printf("\n");
  return 0;
}
