#include "sim.h"
#include "trace.h"

enum { LOAD = 0, STORE = 1, ELEM = 8 };

void (*trace_sink)(const Access *) = cache_access;
int trace_core;

// 发出一次访存。pc 区分程序里不同的访存指令，dep 表示地址依赖上一次访存的结果。
static void emit(int is_write, uint32_t pc, uint32_t addr, int dep) {
  Access a = { trace_core, is_write, addr, pc, dep };
  trace_sink(&a);
}

// 第 i 行第 j 列的元素在以 base 为起点的 n×n 矩阵里的字节地址（行优先存放）
static uint32_t at(uint32_t base, int n, int i, int j) {
  return base + (uint32_t)(i * n + j) * ELEM;
}

void trace_rows(int n) {
  for (int i = 0; i < n; i++)
    for (int j = 0; j < n; j++)
      emit(LOAD, 0x100, at(0, n, i, j), 0);
}

void trace_cols(int n) {
  for (int j = 0; j < n; j++)
    for (int i = 0; i < n; i++)
      emit(LOAD, 0x100, at(0, n, i, j), 0);
}

// 三个矩阵首尾相接，依次存放在地址 0、n*n*8、2*n*n*8 处。三条访存指令的地址分别是 0x100、0x104、0x108。
void trace_matmul(int n) {
  uint32_t A = 0, B = n * n * ELEM, C = 2 * n * n * ELEM;
  for (int i = 0; i < n; i++)
    for (int j = 0; j < n; j++) {
      for (int k = 0; k < n; k++) {      // sum += A[i][k] * B[k][j]
        emit(LOAD, 0x100, at(A, n, i, k), 0);
        emit(LOAD, 0x104, at(B, n, k, j), 0);
      }
      emit(STORE, 0x108, at(C, n, i, j), 0);   // C[i][j] = sum
    }
}

void trace_blocked(int n, int b) {
  uint32_t A = 0, B = n * n * ELEM, C = 2 * n * n * ELEM;
  for (int ii = 0; ii < n; ii += b)
    for (int jj = 0; jj < n; jj += b)
      for (int kk = 0; kk < n; kk += b)
        for (int i = ii; i < ii + b; i++)
          for (int j = jj; j < jj + b; j++) {
            emit(LOAD, 0x200, at(C, n, i, j), 0);   // sum = C[i][j]
            for (int k = kk; k < kk + b; k++) {
              emit(LOAD, 0x204, at(A, n, i, k), 0);
              emit(LOAD, 0x208, at(B, n, k, j), 0);
            }
            emit(STORE, 0x20c, at(C, n, i, j), 0);  // C[i][j] = sum
          }
}

// 在 base 处存放一个 b×b 的小块，行与行紧挨着
static uint32_t tile(uint32_t base, int b, int i, int j) {
  return base + (uint32_t)(i * b + j) * ELEM;
}

// 与 trace_blocked 做同样的计算，但每个小块先被搬进便笺存储，计算只访问便笺存储。
// 便笺存储里依次放 A、B、C 三个小块。搬运用普通的读写完成，写入便笺存储的那一次访存不等待读出的数据。
void trace_blocked_spm(int n, int b) {
  uint32_t A = 0, B = n * n * ELEM, C = 2 * n * n * ELEM;
  uint32_t sA = SPM_BASE, sB = sA + b * b * ELEM, sC = sB + b * b * ELEM;
  for (int ii = 0; ii < n; ii += b)
    for (int jj = 0; jj < n; jj += b) {
      for (int i = 0; i < b; i++)
        for (int j = 0; j < b; j++) {         // 搬入 C 的小块
          emit(LOAD, 0x300, at(C, n, ii + i, jj + j), 0);
          emit(STORE, 0x304, tile(sC, b, i, j), 0);
        }
      for (int kk = 0; kk < n; kk += b) {
        for (int i = 0; i < b; i++)
          for (int j = 0; j < b; j++) {       // 搬入 A 和 B 的小块
            emit(LOAD, 0x308, at(A, n, ii + i, kk + j), 0);
            emit(STORE, 0x30c, tile(sA, b, i, j), 0);
            emit(LOAD, 0x310, at(B, n, kk + i, jj + j), 0);
            emit(STORE, 0x314, tile(sB, b, i, j), 0);
          }
        for (int i = 0; i < b; i++)
          for (int j = 0; j < b; j++) {
            emit(LOAD, 0x318, tile(sC, b, i, j), 0);
            for (int k = 0; k < b; k++) {
              emit(LOAD, 0x31c, tile(sA, b, i, k), 0);
              emit(LOAD, 0x320, tile(sB, b, k, j), 0);
            }
            emit(STORE, 0x324, tile(sC, b, i, j), 0);
          }
      }
      for (int i = 0; i < b; i++)
        for (int j = 0; j < b; j++) {         // 把 C 的小块写回主存
          emit(LOAD, 0x328, tile(sC, b, i, j), 0);
          emit(STORE, 0x32c, at(C, n, ii + i, jj + j), 0);
        }
    }
}

// 指针追逐：nodes 个节点各占 64 字节，节点里存着下一个节点的编号，所有节点连成一个随机的环。
// 每一步的地址都取决于上一步读出的数据，所以 dep 为 1。
void trace_chase(int nodes, int steps) {
  uint32_t *perm = malloc(nodes * sizeof *perm), *next = malloc(nodes * sizeof *next);
  uint32_t seed = 12345;
  for (int i = 0; i < nodes; i++) perm[i] = i;
  for (int i = nodes - 1; i > 0; i--) {         // Sattolo 算法：得到恰好一个环的随机排列
    seed = seed * 1103515245u + 12345u;
    int j = (seed >> 8) % i;
    uint32_t t = perm[i]; perm[i] = perm[j]; perm[j] = t;
  }
  for (int i = 0; i < nodes; i++) next[perm[i]] = perm[(i + 1) % nodes];
  uint32_t p = 0;
  for (int s = 0; s < steps; s++) {
    emit(LOAD, 0x100, p * 64, 1);
    p = next[p];
  }
  free(perm); free(next);
}

void trace_strided(int count, int stride) {
  for (int i = 0; i < count; i++) emit(LOAD, 0x100, (uint32_t)i * stride, 0);
}

void trace_sweep(uint32_t base, uint32_t bytes, int rounds) {
  for (int r = 0; r < rounds; r++)
    for (uint32_t off = 0; off < bytes; off += ELEM)
      emit(LOAD, 0x100, base + off, 0);
}

// 三个数组首尾相接，各有 n 个元素；三条访存指令的地址分别是 0x100、0x104、0x108
void trace_vecadd(int n) {
  uint32_t a = 0, b = n * ELEM, c = 2 * n * ELEM;
  for (int i = 0; i < n; i++) {
    emit(LOAD, 0x100, a + i * ELEM, 0);
    emit(LOAD, 0x104, b + i * ELEM, 0);
    emit(STORE, 0x108, c + i * ELEM, 0);
  }
}
