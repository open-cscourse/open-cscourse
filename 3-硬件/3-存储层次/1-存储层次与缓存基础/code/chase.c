// 在真实机器上测量访问延迟随数组大小的变化。用法：./chase > latency.csv
// 做法是指针追逐：数组里每个 64 字节的块存放下一个要访问的块的编号，
// 这些编号连成一个随机的环，每次访问的地址都要等上一次访问的结果，
// 所以处理器无法重叠多次访问，也无法预测下一个地址。
#define _POSIX_C_SOURCE 199309L
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>

enum { LINE = 64, STEPS = 20000000, TRIALS = 5 };

typedef union { size_t next; char pad[LINE]; } Node;   // 每个节点恰好占一个缓存块

static double now_ns(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec * 1e9 + t.tv_nsec;
}

// 把 n 个节点连成一个随机的环（Sattolo 算法：所有节点恰好在同一个环上）
static void make_cycle(Node *a, size_t n) {
  size_t *perm = malloc(n * sizeof *perm);
  for (size_t i = 0; i < n; i++) perm[i] = i;
  for (size_t i = n - 1; i > 0; i--) {
    size_t j = (size_t)rand() % i;
    size_t t = perm[i]; perm[i] = perm[j]; perm[j] = t;
  }
  for (size_t i = 0; i < n; i++) a[perm[i]].next = perm[(i + 1) % n];
  free(perm);
}

// 沿环走 steps 步，返回平均每步的纳秒数；取多次测量中最短的一次
static double measure(Node *a, size_t steps) {
  double best = 1e30;
  for (int t = 0; t < TRIALS; t++) {
    size_t p = 0;
    double t0 = now_ns();
    for (size_t i = 0; i < steps; i++) p = a[p].next;
    double dt = (now_ns() - t0) / steps;
    if (p == (size_t)-1) puts("");        // 让编译器不能把循环整个删掉
    if (dt < best) best = dt;
  }
  return best;
}

int main(void) {
  printf("size_bytes,ns_per_access\n");
  for (size_t kib = 4; kib <= 256 * 1024; kib *= 2)
    for (int half = 0; half < 2; half++) {          // 每个 2 的幂之间再取一个中间点
      size_t bytes = kib * 1024 + (half ? kib * 512 : 0);
      if (bytes > 256u * 1024 * 1024) break;
      size_t n = bytes / LINE;
      Node *a = aligned_alloc(LINE, n * sizeof(Node));
      make_cycle(a, n);
      printf("%zu,%.3f\n", bytes, measure(a, STEPS));
      fflush(stdout);
      free(a);
    }
  return 0;
}
