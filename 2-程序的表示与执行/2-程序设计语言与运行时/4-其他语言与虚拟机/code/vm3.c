// 第 3 步：给这台虚拟机加一个最小的即时编译器。把一个热点函数的字节码翻译成
// x86-64 机器码，写进 mmap 出来的页，mprotect 成可执行，再跳进去执行。
// 用法：./vm3 [n]   默认 n = 10000000，解释、带检查的即时编译、不带检查的各跑一遍
#define _POSIX_C_SOURCE 200809L                // 严格按 C11 编译时，mmap 与 clock_gettime 要它
#include "vm.h"
#include <string.h>
#include <sys/mman.h>
#include <time.h>

static int32_t ram[RAM_WORDS];
static long reads, writes, executed;

static int32_t rd(int32_t a) {
  reads++;
  return ram[a & RAM_MASK];                    // 掩码就是沙箱的边界检查，写在这一处
}
static void wr(int32_t a, int32_t v) { writes++; ram[a & RAM_MASK] = v; }
static void push(int32_t v) { int32_t s = rd(R_SP); wr(s, v); wr(R_SP, s + 1); }
static int32_t pop(void) { int32_t s = rd(R_SP) - 1; wr(R_SP, s); return rd(s); }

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

// ---------------- 即时编译器 ----------------
// 生成的代码遵守 System V 的调用约定：rdi 是内存基址，esi 是 local 段的基址，
// edx 是 argument 段的基址，返回值放在 eax。虚拟机的栈直接借用机器的栈，
// 一个栈顶元素就是机器栈上的一个 8 字节槽。
typedef int32_t (*jitfn)(int32_t *mem, int32_t lcl, int32_t arg);

static uint8_t *buf;
static size_t len;
static int bounds_check = 1;                   // 关掉它就能量出边界检查的代价

static void emit(const void *b, size_t n) { memcpy(buf + len, b, n); len += n; }
static void emit1(uint8_t b) { emit(&b, 1); }
static void emit_imm32(int32_t v) { emit(&v, 4); }

// 把 段基址 + i 算进 ecx，再按需求与掩码相与。这几条就是访存前的那道边界检查。
static void emit_addr(int seg, int32_t i) {
  emit1(0x89); emit1(seg == S_ARG ? 0xD1 : 0xF1);   // mov ecx, edx / mov ecx, esi
  emit1(0x81); emit1(0xC1); emit_imm32(i);          // add ecx, i
  if (bounds_check) { emit1(0x81); emit1(0xE1); emit_imm32(RAM_MASK); }  // and ecx, mask
}

// 编译 prog[from] 开始、到 OP_RET 为止的一段字节码，返回入口。
static jitfn compile(const struct ins *prog, int32_t from) {
  int32_t at[256];                             // 每条字节码对应的机器码偏移
  int32_t fix[256], fixn = 0;                  // 待回填的跳转：高 16 位存标号
  buf = mmap(NULL, 4096, PROT_READ | PROT_WRITE, MAP_PRIVATE | MAP_ANONYMOUS, -1, 0);
  if (buf == MAP_FAILED) { perror("mmap"); exit(3); }
  len = 0;
  int32_t k = from;
  for (;; k++) {
    at[k - from] = (int32_t)len;
    const struct ins *p = &prog[k];
    switch (p->op) {
    case OP_PUSH:
      if (p->seg == S_CONST) { emit1(0xB8); emit_imm32(p->i); }   // mov eax, 常量
      else { emit_addr(p->seg, p->i); emit1(0x8B); emit1(0x04); emit1(0x8F); }  // mov eax,[rdi+rcx*4]
      emit1(0x50);                                                // push rax
      break;
    case OP_POP:
      emit1(0x58);                                                // pop rax
      emit_addr(p->seg, p->i);
      emit1(0x89); emit1(0x04); emit1(0x8F);                      // mov [rdi+rcx*4], eax
      break;
    case OP_ADD: emit1(0x59); emit1(0x58); emit1(0x01); emit1(0xC8); emit1(0x50); break;
    case OP_SUB: emit1(0x59); emit1(0x58); emit1(0x29); emit1(0xC8); emit1(0x50); break;
    case OP_AND: emit1(0x59); emit1(0x58); emit1(0x21); emit1(0xC8); emit1(0x50); break;
    case OP_OR: emit1(0x59); emit1(0x58); emit1(0x09); emit1(0xC8); emit1(0x50); break;
    case OP_NEG: emit1(0x58); emit1(0xF7); emit1(0xD8); emit1(0x50); break;
    case OP_NOT: emit1(0x58); emit1(0xF7); emit1(0xD0); emit1(0x50); break;
    case OP_EQ: case OP_LT: case OP_GT:
      emit1(0x59); emit1(0x58);                                   // pop rcx; pop rax
      emit1(0x39); emit1(0xC8);                                   // cmp eax, ecx
      emit1(0x0F);
      emit1(p->op == OP_EQ ? 0x94 : p->op == OP_LT ? 0x9C : 0x9F); // sete/setl/setg al
      emit1(0xC0);
      emit1(0x0F); emit1(0xB6); emit1(0xC0);                      // movzx eax, al
      emit1(0xF7); emit1(0xD8);                                   // neg eax：真用全 1 表示
      emit1(0x50);
      break;
    case OP_GOTO:
      emit1(0xE9); fix[fixn++] = (int32_t)len | (p->seg << 20); emit_imm32(0);
      break;
    case OP_IFGOTO:
      emit1(0x58); emit1(0x85); emit1(0xC0);                      // pop rax; test eax, eax
      emit1(0x0F); emit1(0x85);                                   // jnz rel32
      fix[fixn++] = (int32_t)len | (p->seg << 20); emit_imm32(0);
      break;
    case OP_LABEL: break;
    case OP_RET:
      emit1(0x58); emit1(0xC3);                                   // pop rax; ret
      goto done;
    default:
      fprintf(stderr, "这条指令编译器还不认得：%d\n", p->op);
      exit(3);
    }
  }
done:
  for (int32_t j = 0; j < fixn; j++) {         // 回填所有跳转的相对偏移
    int32_t off = fix[j] & 0xFFFFF, tgt = at[label[fix[j] >> 20] - from];
    int32_t rel = tgt - (off + 4);
    memcpy(buf + off, &rel, 4);
  }
  if (mprotect(buf, 4096, PROT_READ | PROT_EXEC) != 0) { perror("mprotect"); exit(3); }
  return (jitfn)(void *)buf;
}

// ---------------- 解释器 ----------------
static int32_t jit_at = -1;                    // 被编译过的那个函数的入口下标
static jitfn jit_code;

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
    case OP_FUNC:
      for (int32_t k = 0; k < p->i; k++) push(0);
      if (pc == jit_at) {                      // 热点函数：帧已经建好，直接跳进机器码
        pc = ret_seq(jit_code(ram, rd(R_LCL), rd(R_ARG)));
        continue;
      }
      break;
    case OP_CALL:
      push(pc + 1);
      push(rd(R_LCL)); push(rd(R_ARG)); push(rd(R_THIS));
      wr(R_ARG, rd(R_SP) - 4 - p->i);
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

enum { L_MAIN, L_WORK, L_LOOP, L_END };

// work(n)：s = 0; i = 0; while (i < n) { s = s + i; i = i + 1; } return s;
static struct ins prog[] = {
  { OP_FUNC, L_MAIN, 0 },
  PUSH(S_STATIC, 0), { OP_CALL, L_WORK, 1 }, OP(OP_HALT),

  { OP_FUNC, L_WORK, 2 },                      // local 0 是 s，local 1 是 i
  { OP_LABEL, L_LOOP, 0 },
  PUSH(S_LOCAL, 1), PUSH(S_ARG, 0), OP(OP_LT), OP(OP_NOT), { OP_IFGOTO, L_END, 0 },
  PUSH(S_LOCAL, 0), PUSH(S_LOCAL, 1), OP(OP_ADD), POP(S_LOCAL, 0),
  PUSH(S_LOCAL, 1), PUSH(S_CONST, 1), OP(OP_ADD), POP(S_LOCAL, 1),
  { OP_GOTO, L_LOOP, 0 },
  { OP_LABEL, L_END, 0 },
  PUSH(S_LOCAL, 0), OP(OP_RET),
};

static double now(void) {
  struct timespec t;
  clock_gettime(CLOCK_MONOTONIC, &t);
  return (double)t.tv_sec + 1e-9 * (double)t.tv_nsec;
}

static int32_t once(int mode, int32_t n, double *sec, long *ins) {
  for (int k = 0; k < RAM_WORDS; k++) ram[k] = 0;
  ram[R_SP] = ram[R_LCL] = ram[R_ARG] = STACK_BASE;
  ram[STATIC_BASE] = n;
  reads = writes = executed = 0;
  jit_at = -1;
  if (mode != 0) {
    bounds_check = (mode == 1);
    jit_at = label[L_WORK];
    jit_code = compile(prog, label[L_WORK] + 1);
  }
  double t0 = now();
  int32_t v = run(prog, label[L_MAIN]);
  *sec = now() - t0;
  *ins = executed;
  return v;
}

int main(int argc, char **argv) {
  int32_t n = argc > 1 ? (int32_t)atol(argv[1]) : 10000000;
  resolve(prog, (int)(sizeof prog / sizeof prog[0]));
  const char *name[] = { "interp", "jit", "raw" };
  double sec[3];
  long ins[3];
  int32_t v[3];
  for (int m = 0; m < 3; m++) v[m] = once(m, n, &sec[m], &ins[m]);
  size_t bytes = len;
  for (int m = 0; m < 3; m++)
    printf("v3 %-6s n=%d sum=%d ins=%ld sec=%.3f\n", name[m], n, v[m], ins[m], sec[m]);
  printf("v3 speedup jit/interp=%.1f raw/interp=%.1f check=%.0f%% code=%zu\n",
         sec[0] / sec[1], sec[0] / sec[2], 100.0 * (sec[1] / sec[2] - 1.0), bytes);
  return v[0] == v[1] && v[1] == v[2] ? 0 : 1;
}
