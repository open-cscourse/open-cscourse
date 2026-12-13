// 第 2 步：在这台虚拟机上跑基于对象的程序。对象是堆上的一块字段，第 0 个字指向
// 一张方法表；方法调用把接收者当第 0 个参数传进去，再按槽号从表里取出目标函数。
// 用法：./vm2 [次数]   同一件事分别用方法调用和普通函数调用做一遍，比较两者的代价
#include "vm.h"

static int32_t ram[RAM_WORDS];
static long reads, writes, executed, calls;
static int32_t heap_top;

static int32_t rd(int32_t a) { reads++; return ram[a & RAM_MASK]; }
static void wr(int32_t a, int32_t v) { writes++; ram[a & RAM_MASK] = v; }
static void push(int32_t v) { int32_t s = rd(R_SP); wr(s, v); wr(R_SP, s + 1); }
static int32_t pop(void) { int32_t s = rd(R_SP) - 1; wr(R_SP, s); return rd(s); }

// 静态段的地址是常数，this 段的基址却要先读一次基址寄存器：字段比静态变量贵在这里。
static int32_t addr(int seg, int32_t i) {
  switch (seg) {
  case S_LOCAL: return rd(R_LCL) + i;
  case S_ARG: return rd(R_ARG) + i;
  case S_THIS: return rd(R_THIS) + i;
  default: return STATIC_BASE + i;
  }
}

enum { NLABEL = 32 };
static int32_t label[NLABEL];
static void resolve(const struct ins *prog, int n) {
  for (int k = 0; k < n; k++)
    if (prog[k].op == OP_LABEL || prog[k].op == OP_FUNC) label[prog[k].seg] = k;
}

static int32_t ret_seq(int32_t rv) {
  int32_t end = rd(R_LCL), ret = rd(end - 4), a = rd(R_ARG);
  wr(a, rv);
  wr(R_SP, a + 1);
  wr(R_THIS, rd(end - 1));
  wr(R_ARG, rd(end - 2));
  wr(R_LCL, rd(end - 3));
  return ret;
}

// 调用序列对普通调用和方法调用是同一套，差别只在目标函数的地址从哪里来。
static int32_t do_call(int32_t target, int32_t pc, int32_t nargs) {
  calls++;
  push(pc + 1);
  push(rd(R_LCL)); push(rd(R_ARG)); push(rd(R_THIS));
  wr(R_ARG, rd(R_SP) - 4 - nargs);
  wr(R_LCL, rd(R_SP));
  return target;
}

static int32_t run(const struct ins *prog, int32_t pc) {
  for (;;) {
    const struct ins *p = &prog[pc];
    int32_t x, y;
    executed++;
    switch (p->op) {
    case OP_PUSH: push(p->seg == S_CONST ? p->i : rd(addr(p->seg, p->i))); break;
    case OP_POP:
      if (p->seg == S_POINTER) wr(R_THIS, pop());  // pop pointer 0 把 this 对准接收者
      else wr(addr(p->seg, p->i), pop());
      break;
    case OP_ADD: y = pop(); x = pop(); push(x + y); break;
    case OP_SUB: y = pop(); x = pop(); push(x - y); break;
    case OP_LT: y = pop(); x = pop(); push(x < y ? -1 : 0); break;
    case OP_NOT: push(~pop()); break;
    case OP_LABEL: break;
    case OP_GOTO: pc = label[p->seg]; continue;
    case OP_IFGOTO: if (pop() != 0) { pc = label[p->seg]; continue; } break;
    case OP_FUNC: for (int32_t k = 0; k < p->i; k++) push(0); break;
    case OP_CALL: pc = do_call(label[p->seg], pc, p->i); continue;
    case OP_RET: pc = ret_seq(pop()); continue;
    case OP_NEW:                               // 分配 1 + i 个字：一个头部字加 i 个字段
      x = heap_top;
      heap_top += 1 + p->i;
      wr(x, p->seg);                           // 头部字放这个类的方法表地址
      for (int32_t k = 0; k < p->i; k++) wr(x + 1 + k, 0);
      push(x + 1);                             // 对象的地址指向第 0 个字段，头部在它前面
      break;
    case OP_CALLV: {                           // p->seg 是方法表的槽号，p->i 是参数个数
      int32_t self = rd(rd(R_SP) - p->i);      // 第 0 个参数就是接收者
      int32_t mt = rd(self - 1);               // 一次访存取出它那张方法表的地址
      pc = do_call(rd(mt + p->seg), pc, p->i); // 再一次访存取出这个槽里的函数
      continue;
    }
    case OP_HALT: return pop();
    default: fprintf(stderr, "未知操作码 %d\n", p->op); exit(2);
    }
    pc++;
  }
}

enum { L_METH, L_PLAIN_MAIN, L_BUMP1, L_BUMP2, L_GET, L_ADD, L_LM, L_EM, L_LP, L_EP };
enum { MT_COUNTER = 64, MT_DOUBLER = 66 };     // 两张方法表放在 64 和 66 号单元

static struct ins prog[] = {
  // 方法调用的那一版：obj.bump(1) 做 n 次，最后 obj.get()
  { OP_FUNC, L_METH, 4 },                      // local 0 对象，local 2 计数，local 3 丢返回值
  { OP_NEW, MT_COUNTER, 1 }, POP(S_LOCAL, 0),
  { OP_LABEL, L_LM, 0 },
  PUSH(S_LOCAL, 2), PUSH(S_STATIC, 1), OP(OP_LT), OP(OP_NOT), { OP_IFGOTO, L_EM, 0 },
  PUSH(S_LOCAL, 0), PUSH(S_CONST, 1), { OP_CALLV, 0, 2 }, POP(S_LOCAL, 3),
  PUSH(S_LOCAL, 2), PUSH(S_CONST, 1), OP(OP_ADD), POP(S_LOCAL, 2),
  { OP_GOTO, L_LM, 0 },
  { OP_LABEL, L_EM, 0 },
  PUSH(S_LOCAL, 0), { OP_CALLV, 1, 1 }, OP(OP_HALT),

  // 普通函数调用的那一版：add(1) 做 n 次，累加值记在静态变量上
  { OP_FUNC, L_PLAIN_MAIN, 4 },
  { OP_LABEL, L_LP, 0 },
  PUSH(S_LOCAL, 2), PUSH(S_STATIC, 1), OP(OP_LT), OP(OP_NOT), { OP_IFGOTO, L_EP, 0 },
  PUSH(S_CONST, 1), { OP_CALL, L_ADD, 1 }, POP(S_LOCAL, 3),
  PUSH(S_LOCAL, 2), PUSH(S_CONST, 1), OP(OP_ADD), POP(S_LOCAL, 2),
  { OP_GOTO, L_LP, 0 },
  { OP_LABEL, L_EP, 0 },
  PUSH(S_STATIC, 0), OP(OP_HALT),

  { OP_FUNC, L_BUMP1, 0 },                     // Counter.bump(this, d)：字段加上 d
  PUSH(S_ARG, 0), POP(S_POINTER, 0),
  PUSH(S_THIS, 0), PUSH(S_ARG, 1), OP(OP_ADD), POP(S_THIS, 0),
  PUSH(S_CONST, 0), OP(OP_RET),

  { OP_FUNC, L_BUMP2, 0 },                     // Doubler.bump(this, d)：字段加上两倍的 d
  PUSH(S_ARG, 0), POP(S_POINTER, 0),
  PUSH(S_THIS, 0), PUSH(S_ARG, 1), PUSH(S_ARG, 1), OP(OP_ADD), OP(OP_ADD), POP(S_THIS, 0),
  PUSH(S_CONST, 0), OP(OP_RET),

  { OP_FUNC, L_GET, 0 },                       // 两个类共用的取字段方法
  PUSH(S_ARG, 0), POP(S_POINTER, 0), PUSH(S_THIS, 0), OP(OP_RET),

  { OP_FUNC, L_ADD, 0 },                       // add(d)：同样的加法，记在静态变量上
  PUSH(S_STATIC, 0), PUSH(S_ARG, 0), OP(OP_ADD), POP(S_STATIC, 0),
  PUSH(S_CONST, 0), OP(OP_RET),
};

struct cost { int32_t v; long ins, reads, writes, calls; };

static struct cost measure(int entry, int32_t mt, long n) {
  for (int k = 0; k < RAM_WORDS; k++) ram[k] = 0;
  heap_top = 4096;
  ram[R_SP] = STACK_BASE;                      // 入口函数的帧就从栈底开始
  ram[R_LCL] = STACK_BASE;
  ram[R_ARG] = STACK_BASE;
  ram[MT_COUNTER] = label[L_BUMP1];            // 方法表就是一串函数地址
  ram[MT_COUNTER + 1] = label[L_GET];
  ram[MT_DOUBLER] = label[L_BUMP2];
  ram[MT_DOUBLER + 1] = label[L_GET];
  ram[STATIC_BASE + 1] = (int32_t)n;           // 循环上限放在静态段的第 1 个单元
  prog[1].seg = (int16_t)mt;                   // new 哪一个类
  reads = writes = executed = calls = 0;
  int32_t v = run(prog, label[entry]);
  struct cost c = { v, executed, reads, writes, calls };
  return c;
}

int main(int argc, char **argv) {
  long n = argc > 1 ? atol(argv[1]) : 100000;
  int nins = (int)(sizeof prog / sizeof prog[0]);
  resolve(prog, nins);
  struct cost m = measure(L_METH, MT_COUNTER, n);
  struct cost d = measure(L_METH, MT_DOUBLER, n);
  struct cost f = measure(L_PLAIN_MAIN, MT_COUNTER, n);
  printf("v2 n=%ld method=%d doubler=%d plain=%d\n", n, m.v, d.v, f.v);
  printf("v2 per-call method ins=%.1f reads=%.1f writes=%.1f\n",
         (double)m.ins / n, (double)m.reads / n, (double)m.writes / n);
  printf("v2 per-call plain  ins=%.1f reads=%.1f writes=%.1f\n",
         (double)f.ins / n, (double)f.reads / n, (double)f.writes / n);
  printf("v2 extra ins=%.1f reads=%.1f writes=%.1f\n",
         (double)(m.ins - f.ins) / n, (double)(m.reads - f.reads) / n,
         (double)(m.writes - f.writes) / n);
  return 0;
}
