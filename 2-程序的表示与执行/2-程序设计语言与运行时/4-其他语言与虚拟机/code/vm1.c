// 第 1 步：加上条件跳转、调用与返回，跑一个递归的斐波那契。
// 用法：./vm1 [n]    默认 n = 20
#include "vm.h"

static int32_t ram[RAM_WORDS];
static long reads, writes, executed, calls;
static int32_t sp_max;                         // 栈到达过的最高位置，用来量帧有多大

static int32_t rd(int32_t a) { reads++; return ram[a & RAM_MASK]; }
static void wr(int32_t a, int32_t v) { writes++; ram[a & RAM_MASK] = v; }

static void push(int32_t v) {
  int32_t s = rd(R_SP);
  wr(s, v); wr(R_SP, s + 1);
  if (s + 1 > sp_max) sp_max = s + 1;
}
static int32_t pop(void) { int32_t s = rd(R_SP) - 1; wr(R_SP, s); return rd(s); }

static int32_t addr(int seg, int32_t i) {
  switch (seg) {
  case S_LOCAL: return rd(R_LCL) + i;
  case S_ARG: return rd(R_ARG) + i;
  case S_THIS: return rd(R_THIS) + i;
  default: return STATIC_BASE + i;
  }
}

// 标号解析：扫一遍指令序列，把 OP_LABEL 和 OP_FUNC 的编号记成指令下标。
// 真正的翻译器在这一遍里还顺手生成目标代码，这里只需记住跳到哪儿。
enum { NLABEL = 32 };
static int32_t label[NLABEL];
static void resolve(const struct ins *prog, int n) {
  for (int k = 0; k < n; k++)
    if (prog[k].op == OP_LABEL || prog[k].op == OP_FUNC) label[prog[k].seg] = k;
}

// 标准的返回序列：返回值盖住第 0 个参数，调用者看到的正是参数被换成了返回值。
static int32_t ret_seq(int32_t rv) {
  int32_t end = rd(R_LCL);                     // 帧的上边界就是局部变量区的基址
  int32_t ret = rd(end - 4);                   // 返回地址压在帧的最下面
  int32_t a = rd(R_ARG);
  wr(a, rv);
  wr(R_SP, a + 1);
  wr(R_THIS, rd(end - 1));
  wr(R_ARG, rd(end - 2));
  wr(R_LCL, rd(end - 3));
  return ret;
}

static int32_t run(const struct ins *prog, int32_t pc) {
  for (;;) {
    const struct ins *p = &prog[pc];
    int32_t x, y;
    executed++;
    switch (p->op) {
    case OP_PUSH: push(p->seg == S_CONST ? p->i : rd(addr(p->seg, p->i))); break;
    case OP_POP: wr(addr(p->seg, p->i), pop()); break;
    case OP_ADD: y = pop(); x = pop(); push(x + y); break;
    case OP_SUB: y = pop(); x = pop(); push(x - y); break;
    case OP_NEG: push(-pop()); break;
    case OP_EQ: y = pop(); x = pop(); push(x == y ? -1 : 0); break;
    case OP_LT: y = pop(); x = pop(); push(x < y ? -1 : 0); break;
    case OP_GT: y = pop(); x = pop(); push(x > y ? -1 : 0); break;
    case OP_AND: y = pop(); x = pop(); push(x & y); break;
    case OP_OR: y = pop(); x = pop(); push(x | y); break;
    case OP_NOT: push(~pop()); break;
    case OP_LABEL: break;
    case OP_GOTO: pc = label[p->seg]; continue;
    case OP_IFGOTO: if (pop() != 0) { pc = label[p->seg]; continue; } break;
    case OP_FUNC: for (int32_t k = 0; k < p->i; k++) push(0); break;
    case OP_CALL:                              // p->seg 是被调函数的标号，p->i 是参数个数
      calls++;
      push(pc + 1);                            // 返回地址
      push(rd(R_LCL)); push(rd(R_ARG)); push(rd(R_THIS));
      wr(R_ARG, rd(R_SP) - 4 - p->i);          // 第 0 个参数的位置
      wr(R_LCL, rd(R_SP));
      pc = label[p->seg];
      continue;
    case OP_RET: pc = ret_seq(pop()); continue;
    case OP_HALT: return pop();
    default: fprintf(stderr, "未知操作码 %d\n", p->op); exit(2);
    }
    pc++;
  }
}

enum { L_MAIN, L_FIB, L_BASE };

// fib(n) = n < 2 ? n : fib(n-1) + fib(n-2)，手写成字节码。
static struct ins prog[] = {
  { OP_FUNC, L_MAIN, 0 },
  PUSH(S_CONST, 20),
  { OP_CALL, L_FIB, 1 },
  OP(OP_HALT),

  { OP_FUNC, L_FIB, 0 },                       // fib 没有局部变量
  PUSH(S_ARG, 0), PUSH(S_CONST, 2), OP(OP_LT),
  { OP_IFGOTO, L_BASE, 0 },
  PUSH(S_ARG, 0), PUSH(S_CONST, 1), OP(OP_SUB), { OP_CALL, L_FIB, 1 },
  PUSH(S_ARG, 0), PUSH(S_CONST, 2), OP(OP_SUB), { OP_CALL, L_FIB, 1 },
  OP(OP_ADD), OP(OP_RET),
  { OP_LABEL, L_BASE, 0 },
  PUSH(S_ARG, 0), OP(OP_RET),
};

int main(int argc, char **argv) {
  int n = argc > 1 ? atoi(argv[1]) : 20;
  prog[1].i = n;
  int nins = (int)(sizeof prog / sizeof prog[0]);
  resolve(prog, nins);
  ram[R_SP] = STACK_BASE;                      // 启动代码只做这一件事，然后进 main
  ram[R_LCL] = ram[R_ARG] = STACK_BASE;
  int32_t v = run(prog, label[L_MAIN]);
  printf("v1 n=%d fib=%d calls=%ld ins=%ld reads=%ld writes=%ld depth=%d\n",
         n, v, calls, executed, reads, writes, sp_max - STACK_BASE);
  return 0;
}
