// 拿去编译成机器码、再交给解码器扫描的一小段 C。这里挑的是编译器最常生成的几种代码：
// 数组遍历、结构体字段访问、指针追踪、带条件的循环和一次函数调用。
#include <stddef.h>

typedef struct { int key; int val; struct node *next; } node;

long sum(const int *a, long n) {
  long s = 0;
  for (long i = 0; i < n; i++) s += a[i];
  return s;
}

long weighted(const int *a, const long *w, long n) {
  long s = 0;
  for (long i = 0; i < n; i++) s += (long)a[i] * w[i];
  return s;
}

int lookup(const node *p, int key) {
  for (; p; p = (const node *)p->next)
    if (p->key == key) return p->val;
  return -1;
}

size_t count(const char *s, char c) {
  size_t k = 0;
  while (*s) k += (size_t)(*s++ == c);
  return k;
}

long clamp_sum(const int *a, long n, int lo, int hi) {
  long s = 0;
  for (long i = 0; i < n; i++) {
    int v = a[i] < lo ? lo : a[i] > hi ? hi : a[i];
    s += v;
  }
  return s;
}

long total(const int *a, const long *w, long n, int lo, int hi) {
  return sum(a, n) + weighted(a, w, n) + clamp_sum(a, n, lo, hi);
}
