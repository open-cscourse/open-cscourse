#include <stdio.h>

#define N 4

int A[N][N], B[N][N], C[N][N];
int use_a[N][N], use_b[N][N];        // 统计每个元素被读取的次数

void matmul(void) {
  for (int i = 0; i < N; i++)
    for (int j = 0; j < N; j++) {
      int s = 0;
      for (int k = 0; k < N; k++) {
        s += A[i][k] * B[k][j];
        use_a[i][k]++;               // A[i][k] 参与了 C[i][j] 的计算
        use_b[k][j]++;
      }
      C[i][j] = s;
    }
}

int main(void) {
  for (int i = 0; i < N; i++)
    for (int j = 0; j < N; j++) { A[i][j] = i + 2 * j + 1; B[i][j] = 3 * i - j + 2; }
  matmul();
  int lo = 1 << 30, hi = 0;
  for (int i = 0; i < N; i++)
    for (int j = 0; j < N; j++) {
      if (use_a[i][j] < lo) lo = use_a[i][j];
      if (use_a[i][j] > hi) hi = use_a[i][j];
      if (use_b[i][j] < lo) lo = use_b[i][j];
      if (use_b[i][j] > hi) hi = use_b[i][j];
    }
  printf("uses min=%d max=%d\n", lo, hi);
  printf("reads=%d distinct=%d\n", 2 * N * N * N, 2 * N * N);
  printf("C=");
  for (int i = 0; i < N; i++)
    for (int j = 0; j < N; j++) printf(" %d", C[i][j]);
  printf("\n");
  return 0;
}
