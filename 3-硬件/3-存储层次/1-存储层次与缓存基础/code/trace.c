#include "sim.h"
#include "trace.h"

enum { LOAD = 0, STORE = 1, ELEM = 8 };

// 第 i 行第 j 列的元素在以 base 为起点的 n×n 矩阵里的字节地址（行优先存放）
static uint32_t at(uint32_t base, int n, int i, int j) {
  return base + (uint32_t)(i * n + j) * ELEM;
}

void trace_rows(int n) {
  for (int i = 0; i < n; i++)
    for (int j = 0; j < n; j++)
      cache_access(LOAD, at(0, n, i, j));
}

void trace_cols(int n) {
  for (int j = 0; j < n; j++)
    for (int i = 0; i < n; i++)
      cache_access(LOAD, at(0, n, i, j));
}

// 三个矩阵首尾相接，依次存放在地址 0、n*n*8、2*n*n*8 处
void trace_matmul(int n) {
  uint32_t A = 0, B = n * n * ELEM, C = 2 * n * n * ELEM;
  for (int i = 0; i < n; i++)
    for (int j = 0; j < n; j++) {
      for (int k = 0; k < n; k++) {      // sum += A[i][k] * B[k][j]
        cache_access(LOAD, at(A, n, i, k));
        cache_access(LOAD, at(B, n, k, j));
      }
      cache_access(STORE, at(C, n, i, j));   // C[i][j] = sum
    }
}

void trace_blocked(int n, int b) {
  uint32_t A = 0, B = n * n * ELEM, C = 2 * n * n * ELEM;
  for (int ii = 0; ii < n; ii += b)
    for (int jj = 0; jj < n; jj += b)
      for (int kk = 0; kk < n; kk += b)
        for (int i = ii; i < ii + b; i++)
          for (int j = jj; j < jj + b; j++) {
            cache_access(LOAD, at(C, n, i, j));   // sum = C[i][j]
            for (int k = kk; k < kk + b; k++) {
              cache_access(LOAD, at(A, n, i, k));
              cache_access(LOAD, at(B, n, k, j));
            }
            cache_access(STORE, at(C, n, i, j));  // C[i][j] = sum
          }
}
