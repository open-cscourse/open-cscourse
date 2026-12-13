// 第 0 步：一台最小的栈式虚拟机。十二条指令，四个内存段，指令序列手写。
// 用法：./vm0        打印算出来的值和这一趟的访存次数
#include "vm.h"

static int32_t ram[RAM_WORDS];                 // 段、栈、堆都在这一块内存里
static long reads, writes, executed;           // 实测用的计数器

// 所有访存都从这两个函数走，所以边界检查只需写在这里一处。
static int32_t rd(int32_t a) { reads++; return ram[a & RAM_MASK]; }
static void wr(int32_t a, int32_t v) { writes++; ram[a & RAM_MASK] = v; }

static void push(int32_t v) { int32_t s = rd(R_SP); wr(s, v); wr(R_SP, s + 1); }
static int32_t pop(void) { int32_t s = rd(R_SP) - 1; wr(R_SP, s); return rd(s); }

// 段编号加下标翻译成真实地址：三个浮动段查基址寄存器，静态区的基址是常数。
static int32_t addr(int seg, int32_t i) {
  switch (seg) {
  case S_LOCAL: return rd(R_LCL) + i;
  case S_ARG: return rd(R_ARG) + i;
  case S_THIS: return rd(R_THIS) + i;
  default: return STATIC_BASE + i;
  }
}

static void run(const struct ins *prog) {
  for (const struct ins *p = prog;; p++) {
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
    case OP_HALT: return;
    default: fprintf(stderr, "未知操作码 %d\n", p->op); exit(2);
    }
  }
}

// 手写的指令序列，算的是 local 0 = (arg 0 + 3) - (arg 1 + 1) 与 local 1 = arg 0 < arg 1。
// 注意每条指令都不必指出操作数在哪个寄存器里：操作数的位置由栈顶约定好了。
static const struct ins prog[] = {
  PUSH(S_ARG, 0), PUSH(S_CONST, 3), OP(OP_ADD),
  PUSH(S_ARG, 1), PUSH(S_CONST, 1), OP(OP_ADD),
  OP(OP_SUB), POP(S_LOCAL, 0),
  PUSH(S_ARG, 0), PUSH(S_ARG, 1), OP(OP_LT), POP(S_LOCAL, 1),
  OP(OP_HALT),
};

int main(void) {
  ram[R_SP] = STACK_BASE;                      // 栈从 256 号单元往高地址长
  ram[R_ARG] = 100;                            // 两个参数放在 100 号单元起
  ram[R_LCL] = 110;
  ram[100] = 40;
  ram[101] = 60;
  run(prog);
  printf("v0 local0=%d local1=%d ins=%ld reads=%ld writes=%ld\n",
         ram[110], ram[111], executed, reads, writes);
  return 0;
}
