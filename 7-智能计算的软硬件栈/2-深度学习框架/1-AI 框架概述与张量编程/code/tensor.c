// 最小张量的实现：缓冲区的分配与复用、元数据的四种改法、按步长遍历的按元素算子，
// 以及一张按算子和设备索引的分派表。各步的 t0.c 到 t4.c 都链接这个文件。
#define _POSIX_C_SOURCE 199309L   // clock_gettime 在 C11 之外，由 POSIX 提供
#include "tensor.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

long t_alloc_new, t_alloc_hit, t_calls[DEV_N];

// ---- 缓冲区的分配器：每个设备一条空闲块链表，大小对得上就直接复用 ----
typedef struct Block { struct Block *next; size_t bytes; void *p; } Block;
static Block *freelist[DEV_N];

static void *buf_alloc(Dev dev, size_t bytes) {
  for (Block **q = &freelist[dev]; *q; q = &(*q)->next)
    if ((*q)->bytes == bytes) {               // 池子里有同样大小的块，不必再向系统要
      Block *b = *q; void *p = b->p;
      *q = b->next; free(b); t_alloc_hit++;
      return p;
    }
  t_alloc_new++;
  void *p = calloc(bytes, 1);
  if (!p) { fprintf(stderr, "缓冲区分配失败\n"); exit(1); }
  return p;
}

void t_release(const Tensor *t) {              // 把缓冲区还给池子，等着下一次被认领
  Block *b = malloc(sizeof *b);
  if (!b) exit(1);
  size_t e = t->dtype == F32 ? sizeof(float) : sizeof(int);
  b->p = t->buf; b->bytes = (size_t)t_numel(t) * e;
  b->next = freelist[t->dev]; freelist[t->dev] = b;
}

// ---- 元数据与寻址 ----
long t_numel(const Tensor *t) {
  long n = 1;
  for (int i = 0; i < t->ndim; i++) n *= t->shape[i];
  return n;
}

long t_at(const Tensor *t, const int *idx) {   // 偏移加上各维下标与步长的内积
  long k = t->offset;
  for (int i = 0; i < t->ndim; i++) k += (long)idx[i] * t->stride[i];
  return k;
}

void t_step(const Tensor *t, int *idx) {       // 末维加一，满了就进位到前一维
  for (int i = t->ndim - 1; i >= 0; i--) {
    if (++idx[i] < t->shape[i]) return;
    idx[i] = 0;
  }
}

int t_is_contiguous(const Tensor *t) {         // 与偏移无关，只看步长这一组数
  long n = 1;
  for (int i = t->ndim - 1; i >= 0; i--) {
    if (t->shape[i] != 1 && t->stride[i] != (int)n) return 0;
    n *= t->shape[i];
  }
  return 1;
}

Tensor t_new(int ndim, const int *shape, DType dtype, Dev dev) {
  Tensor t;
  memset(&t, 0, sizeof t);
  t.ndim = ndim; t.dtype = dtype; t.dev = dev;
  long n = 1;
  for (int i = ndim - 1; i >= 0; i--) {        // 行主序：末维步长为一，往前逐维相乘
    t.shape[i] = shape[i];
    t.stride[i] = (int)n;
    n *= shape[i];
  }
  t.buf = buf_alloc(dev, (size_t)n * (dtype == F32 ? sizeof(float) : sizeof(int)));
  return t;
}

Tensor t_transpose(Tensor t, int i, int j) {   // 交换两维：形状和步长一起换，缓冲区不动
  int s = t.shape[i], d = t.stride[i];
  t.shape[i] = t.shape[j]; t.stride[i] = t.stride[j];
  t.shape[j] = s;          t.stride[j] = d;
  return t;
}

Tensor t_slice(Tensor t, int dim, int begin, int len) {  // 切片：偏移前移，这一维变短
  t.offset += begin * t.stride[dim];
  t.shape[dim] = len;
  return t;
}

Tensor t_expand(Tensor t, int dim, int len) {  // 广播：步长置零，走一格原地不动
  t.shape[dim] = len;
  t.stride[dim] = 0;
  return t;
}

Tensor t_compact(const Tensor *t) {            // 新开一块缓冲区，按逻辑顺序逐个填进去
  Tensor c = t_new(t->ndim, t->shape, t->dtype, t->dev);
  int idx[MAXDIM] = { 0 };
  long n = t_numel(t);
  for (long k = 0; k < n; k++, t_step(t, idx))
    ((float *)c.buf)[k] = ((float *)t->buf)[t_at(t, idx)];
  return c;
}

float t_get(const Tensor *t, int i, int j) {
  int idx[MAXDIM] = { i, j, 0, 0 };
  return ((float *)t->buf)[t_at(t, idx)];
}

void t_set(const Tensor *t, int i, int j, float v) {
  int idx[MAXDIM] = { i, j, 0, 0 };
  ((float *)t->buf)[t_at(t, idx)] = v;
}

// ---- 按元素算子：一个循环，三组步长 ----
void t_ewise_f32(const Tensor *a, const Tensor *b, Tensor *c, int mul) {
  int idx[MAXDIM] = { 0 };
  long n = t_numel(c);
  float *A = a->buf, *B = b->buf, *C = c->buf;
  for (long k = 0; k < n; k++, t_step(c, idx)) {
    float x = A[t_at(a, idx)], y = B[t_at(b, idx)];
    C[t_at(c, idx)] = mul ? x * y : x + y;
  }
}

// 三个操作数都连续时可以走的快路径：下标就是 0 到 n−1，编译器能把它向量化
void t_flat_add(const Tensor *a, const Tensor *b, Tensor *c) {
  const float *A = (const float *)a->buf + a->offset;
  const float *Bp = (const float *)b->buf + b->offset;
  float *C = (float *)c->buf + c->offset;
  long n = t_numel(c);
  for (long k = 0; k < n; k++) C[k] = A[k] + Bp[k];
}

static void ewise_i32(const Tensor *a, const Tensor *b, Tensor *c, int mul) {
  int idx[MAXDIM] = { 0 };
  long n = t_numel(c);
  int *A = a->buf, *B = b->buf, *C = c->buf;
  for (long k = 0; k < n; k++, t_step(c, idx)) {
    int x = A[t_at(a, idx)], y = B[t_at(b, idx)];
    C[t_at(c, idx)] = mul ? x * y : x + y;
  }
}

static void cpu_add(const Tensor *a, const Tensor *b, Tensor *c) {
  switch (c->dtype) {                          // 第二次分派：按数据类型选一份实现
    case F32: t_ewise_f32(a, b, c, 0); break;
    case I32: ewise_i32(a, b, c, 0);   break;
  }
}

static void cpu_mul(const Tensor *a, const Tensor *b, Tensor *c) {
  switch (c->dtype) {
    case F32: t_ewise_f32(a, b, c, 1); break;
    case I32: ewise_i32(a, b, c, 1);   break;
  }
}

// ---- 分派表：纵轴是算子，横轴是设备，表项是核函数 ----
static Kernel table[OP_N][DEV_N];

void t_register(Op op, Dev dev, Kernel f) { table[op][dev] = f; }

int t_has(Op op, Dev dev) { return table[op][dev] != NULL; }

void t_call(Op op, const Tensor *a, const Tensor *b, Tensor *c) {
  Kernel f = table[op][c->dev];                 // 第一次分派：按算子和设备查表
  if (!f) {
    fprintf(stderr, "算子 %d 在设备 %d 上没有注册\n", (int)op, (int)c->dev);
    exit(1);
  }
  t_calls[c->dev]++;
  f(a, b, c);
}

void t_boot(void) {
  t_register(OP_ADD, CPU, cpu_add);
  t_register(OP_MUL, CPU, cpu_mul);
}

// ---- 二维矩阵乘：本小节只用它做前向与反向里的那几次乘法 ----
void t_matmul(const Tensor *a, const Tensor *b, Tensor *c) {
  for (int i = 0; i < c->shape[0]; i++)
    for (int j = 0; j < c->shape[1]; j++) {
      float s = 0;
      for (int k = 0; k < a->shape[1]; k++) s += t_get(a, i, k) * t_get(b, k, j);
      t_set(c, i, j, s);
    }
}

double t_now(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec + 1e-9 * (double)ts.tv_nsec;
}
