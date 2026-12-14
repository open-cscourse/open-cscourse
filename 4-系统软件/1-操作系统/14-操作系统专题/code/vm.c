// 一台最小的内核内虚拟机：先解释执行并逐条检查，再把检查提到装载时做一遍。
// 用来说明“先验证它会停、不会越界”在实现上具体是哪几条规则。
#define _GNU_SOURCE
#include <stdio.h>
#include <stdint.h>
#include <string.h>
#include <time.h>

enum {                                 // 指令集：两个寄存器 A 与 X，四格便笺
  LD_IMM, LD_ABS, LD_IND, LD_LEN, ST, LD_MEM,
  ADD_IMM, AND_IMM, TAX, JEQ, JGE, JSET, RET_A, RET_IMM, NOP_LAST
};
struct insn { uint8_t op, jt, jf; uint32_t k; };   // jt 与 jf 是无符号的前向偏移

#define NREG 4
struct vm { const uint8_t *pkt; uint32_t len; };

// 第一版：解释器自己逐条检查，每执行一条都要付这些检查的钱
static int interp(const struct insn *p, int n, struct vm *v, uint32_t *out) {
  uint32_t A = 0, X = 0, M[NREG] = {0};
  for (int pc = 0; ; ) {
    if (pc < 0 || pc >= n) return -1;            // 程序计数器越界
    struct insn i = p[pc];
    if (i.op >= NOP_LAST) return -2;             // 未知操作码
    switch (i.op) {
      case LD_IMM: A = i.k; break;
      case LD_ABS: if (i.k >= v->len) return -3; A = v->pkt[i.k]; break;
      case LD_IND: if (X + i.k >= v->len) return -3; A = v->pkt[X + i.k]; break;
      case LD_LEN: A = v->len; break;
      case ST: if (i.k >= NREG) return -4; M[i.k] = A; break;
      case LD_MEM: if (i.k >= NREG) return -4; A = M[i.k]; break;
      case ADD_IMM: A += i.k; break;
      case AND_IMM: A &= i.k; break;
      case TAX: X = A; break;
      case RET_A: *out = A; return 0;
      case RET_IMM: *out = i.k; return 0;
      default: break;
    }
    int t = i.op == JEQ ? (A == i.k) : i.op == JGE ? (A >= i.k)
          : i.op == JSET ? ((A & i.k) != 0) : -1;
    pc += t < 0 ? 1 : 1 + (t ? i.jt : i.jf);     // 偏移无符号，只能往前跳
  }
}

// 装载时的验证器。五条规则合起来保证：一定停得下来，一定不越界
static const char *verify(const struct insn *p, int n, uint32_t len) {
  if (n <= 0) return "程序为空";
  if (p[n - 1].op != RET_A && p[n - 1].op != RET_IMM) return "最后一条不是返回";
  for (int pc = 0; pc < n; pc++) {
    struct insn i = p[pc];
    if (i.op >= NOP_LAST) return "未知操作码";
    if (i.op == LD_ABS && i.k >= len) return "定长访问越界";
    if ((i.op == ST || i.op == LD_MEM) && i.k >= NREG) return "便笺下标越界";
    if (i.op == JEQ || i.op == JGE || i.op == JSET) {
      if (pc + 1 + i.jt >= n || pc + 1 + i.jf >= n) return "跳转越过程序末尾";
    }
  }
  return NULL;
}

// 第二版：验证过的程序交给这个不做检查的解释器，只剩变址访问要在运行时查
static int fast(const struct insn *p, int n, struct vm *v, uint32_t *out) {
  (void)n;
  uint32_t A = 0, X = 0, M[NREG] = {0};
  for (int pc = 0; ; ) {
    struct insn i = p[pc];
    switch (i.op) {
      case LD_IMM: A = i.k; break;
      case LD_ABS: A = v->pkt[i.k]; break;
      case LD_IND: if (X + i.k >= v->len) return -3; A = v->pkt[X + i.k]; break;
      case LD_LEN: A = v->len; break;
      case ST: M[i.k] = A; break;
      case LD_MEM: A = M[i.k]; break;
      case ADD_IMM: A += i.k; break;
      case AND_IMM: A &= i.k; break;
      case TAX: X = A; break;
      case RET_A: *out = A; return 0;
      case RET_IMM: *out = i.k; return 0;
      default: break;
    }
    int t = i.op == JEQ ? (A == i.k) : i.op == JGE ? (A >= i.k)
          : i.op == JSET ? ((A & i.k) != 0) : -1;
    pc += t < 0 ? 1 : 1 + (t ? i.jt : i.jf);
  }
}

// 被过滤的记录格式：[类型 1 字节][长度 2 字节][等级 1 字节][正文 …]
// 过滤条件：类型为 2、等级不低于 3，且正文的最后一个字节是 0x0A
#define REC 64
static const struct insn prog[] = {
  { LD_ABS,  0, 0, 0 },          // A = 类型
  { JEQ,     0, 7, 2 },          // 不是 2 就跳到“丢掉”那一条
  { LD_ABS,  0, 0, 3 },          // A = 等级
  { JGE,     0, 5, 3 },          // 小于 3 也跳到“丢掉”那一条
  { LD_ABS,  0, 0, 2 },          // A = 长度的低字节
  { ADD_IMM, 0, 0, 3 },          // A = 正文最后一个字节的下标
  { TAX,     0, 0, 0 },          // X = A
  { LD_IND,  0, 0, 0 },          // A = pkt[X]，下标在运行时才知道
  { JEQ,     1, 0, 0x0A },
  { RET_IMM, 0, 0, 0 },          // 丢掉
  { RET_IMM, 0, 0, 1 },          // 收下
};
#define NPROG ((int)(sizeof prog / sizeof prog[0]))

static double now(void) {
  struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t);
  return t.tv_sec + t.tv_nsec * 1e-9;
}

static double bench(int which, const struct insn *p, int n, struct vm *v, long iter) {
  double best = 1e30;
  for (int r = 0; r < 5; r++) {
    uint32_t out = 0; long acc = 0;
    double t0 = now();
    for (long i = 0; i < iter; i++) {
      if (which ? fast(p, n, v, &out) : interp(p, n, v, &out)) return -1;
      acc += out;
    }
    double d = (now() - t0) / iter * 1e9;
    if (d < best) best = d;
    if (acc < 0) return -1;
  }
  return best;
}

int main(void) {
  uint8_t buf[REC];
  memset(buf, 0, sizeof buf);
  buf[0] = 2; buf[1] = 0; buf[2] = 20; buf[3] = 4; buf[23] = 0x0A;
  struct vm v = { buf, REC };

  const char *why = verify(prog, NPROG, REC);
  printf("验证过滤程序：%s\n", why ? why : "通过");

  uint32_t out = 0;
  interp(prog, NPROG, &v, &out);
  printf("这条记录的判定：%u\n", out);
  buf[3] = 1;                                   // 等级降到 1，应当被丢掉
  interp(prog, NPROG, &v, &out);
  printf("等级降到 1 之后：%u\n", out);
  buf[3] = 4; buf[23] = 0;                      // 末字节不对，也应当被丢掉
  interp(prog, NPROG, &v, &out);
  printf("末字节改掉之后：%u\n", out);
  buf[23] = 0x0A;

  // 四个坏程序，验证器应当逐个拦住
  struct insn bad1[] = { { LD_ABS, 0, 0, 0 } };                     // 不以返回结尾
  struct insn bad2[] = { { LD_ABS, 0, 0, 4096 }, { RET_A, 0, 0, 0 } };  // 定长越界
  struct insn bad3[] = { { JEQ, 200, 0, 0 }, { RET_A, 0, 0, 0 } };  // 跳出程序
  struct insn bad4[] = { { ST, 0, 0, 9 }, { RET_A, 0, 0, 0 } };     // 便笺越界
  struct { const char *name; struct insn *p; int n; } bad[] = {
    { "不以返回结尾", bad1, 1 }, { "定长访问越界", bad2, 2 },
    { "跳转越过末尾", bad3, 2 }, { "便笺下标越界", bad4, 2 },
  };
  for (int i = 0; i < 4; i++) {
    why = verify(bad[i].p, bad[i].n, REC);
    printf("坏程序 %s：%s\n", bad[i].name, why ? why : "没拦住");
  }

  long iter = 2000000;
  printf("逐条检查的解释器 %.2f 纳秒每次\n", bench(0, prog, NPROG, &v, iter));
  printf("验证后不检查的解释器 %.2f 纳秒每次\n", bench(1, prog, NPROG, &v, iter));
  printf("程序 %d 条指令，一次判定最多执行 %d 条\n", NPROG, NPROG);
  return 0;
}
