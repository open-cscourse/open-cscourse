// 各阶段的核共用的部分：指令的译码、取指与分支预测、执行单元的计算、逐周期的流水线视图。
#include <stdio.h>
#include <string.h>
#include "machine.h"

#ifndef WIDTH
#define WIDTH 2  // 取指、重命名、发射、提交每个周期最多处理的指令条数
#endif
enum { LAT_ALU = 1, LAT_MUL = 4, LAT_LW = 3 };  // 各类指令在执行单元里占用的周期数

typedef enum { ALU, MUL, LW, SW, BEQ, JAL, CSR, MRET, TRAP } Kind;

typedef struct {  // 译码之后的一条指令
  Kind kind;
  uint32_t pc, inst;
  int rd, rs1, rs2;  // 目的寄存器与两个源寄存器的编号，不用时为 0
  int32_t imm;
  int bimm, sub;   // 第二个操作数是否为立即数，是否做减法
  int lat;         // 执行需要的周期数
  int pred;        // 取指时预测 beq 是否成立
  uint32_t cause;  // 异常原因，只对 TRAP 有意义
  long seq;        // 按取指顺序给每条动态指令编的号，错误路径上的也有编号
} Uop;

static int is_mem(const Uop *u) { return u->kind == LW || u->kind == SW; }

// 译码。x0 恒为 0，所以把不用的寄存器编号都写成 0，它们永远不会构成相关。
static Uop decode(uint32_t pc, uint32_t inst) {
  // 默认是非法指令
  Uop u = { .kind = TRAP, .pc = pc, .inst = inst, .lat = LAT_ALU, .cause = 2 };
  int rd = BITS(inst, 11, 7), rs1 = BITS(inst, 19, 15), rs2 = BITS(inst, 24, 20);
  int32_t immI = SEXT(BITS(inst, 31, 20), 12);
  switch (BITS(inst, 6, 0)) {
  case 0x33:  // add、sub、mul
    u.kind = BITS(inst, 25, 25) ? MUL : ALU;
    u.lat = u.kind == MUL ? LAT_MUL : LAT_ALU;
    u.rd = rd; u.rs1 = rs1; u.rs2 = rs2; u.sub = BITS(inst, 30, 30);
    break;
  case 0x13:  // addi
    u.kind = ALU; u.rd = rd; u.rs1 = rs1; u.imm = immI; u.bimm = 1;
    break;
  case 0x03:  // lw
    u.kind = LW; u.lat = LAT_LW; u.rd = rd; u.rs1 = rs1; u.imm = immI;
    break;
  case 0x23:  // sw
    u.kind = SW; u.rs1 = rs1; u.rs2 = rs2;
    u.imm = SEXT(BITS(inst, 31, 25) << 5 | BITS(inst, 11, 7), 12);
    break;
  case 0x63:  // beq
    u.kind = BEQ; u.rs1 = rs1; u.rs2 = rs2;
    u.imm = SEXT(BITS(inst, 31, 31) << 12 | BITS(inst, 7, 7) << 11 |
                 BITS(inst, 30, 25) << 5  | BITS(inst, 11, 8) << 1, 13);
    break;
  case 0x6f:  // jal
    u.kind = JAL; u.rd = rd;
    u.imm = SEXT(BITS(inst, 31, 31) << 20 | BITS(inst, 19, 12) << 12 |
                 BITS(inst, 20, 20) << 11 | BITS(inst, 30, 21) << 1, 21);
    break;
  case 0x73: {  // ecall、mret、csrrw
    uint32_t csr = BITS(inst, 31, 20);
    if (inst == 0x00000073) u.cause = 11;  // ecall 也是一次异常，原因编号为 11
    else if (inst == 0x30200073) u.kind = MRET;
    else if (BITS(inst, 14, 12) == 1 && (csr == 0x305 || csr == 0x341 || csr == 0x342)) {
      u.kind = CSR; u.rd = rd; u.rs1 = rs1; u.imm = csr;
    }
    break;
  }
  }
  return u;
}

// 执行单元的计算。a、b 是两个源寄存器的值，对 lw 和 sw 返回访存地址。
static uint32_t result(const Uop *u, uint32_t a, uint32_t b) {
  uint32_t bb = u->bimm ? (uint32_t)u->imm : b;
  switch (u->kind) {
  case ALU: return u->sub ? a - bb : a + bb;
  case MUL: return a * b;
  case JAL: return u->pc + 4;   // jal 写回的是返回地址
  default:  return a + u->imm;  // lw、sw 的地址
  }
}

// ---------------------------------------------------------------------------
// 取指与分支预测。预测器的内容见上一小节，这里用最简单的静态预测：
// 向后的 beq（循环的回跳）预测成立，向前的预测不成立，jal 总是成立。

enum { FQSIZE = 8 };
static Uop fq[FQSIZE];  // 取指队列
static int fqn;
static long nseq;     // 已经取出的动态指令条数
static int no_fetch;  // 为 1 时本周期不取指，用来模拟重定向多花的一个周期

// ---------------------------------------------------------------------------
// 流水线视图：tl[s][c] 记录第 s 条动态指令在第 c 个周期所处的阶段。
enum { MAXI = 400, MAXC = 200 };
static char tl[MAXI][MAXC];
static Uop logged[MAXI];

static void mark(long seq, char ch) { if (seq < MAXI && cycle < MAXC) tl[seq][cycle] = ch; }

static void fetch(void) {
  if (no_fetch) { no_fetch = 0; return; }
  for (int n = 0; n < WIDTH && fqn < FQSIZE && pc < prog_end; n++) {
    Uop u = decode(pc, imem[pc / 4]);
    u.seq = nseq++;
    u.pred = u.kind == JAL || (u.kind == BEQ && u.imm < 0);
    if (u.seq < MAXI) logged[u.seq] = u;
    mark(u.seq, 'F');
    fq[fqn++] = u;
    // 预测成立时，取指组到此为止，下个周期从目标处取
    if (u.pred) { pc = u.pc + u.imm; break; }
    pc += 4;
  }
}

static const char *dis(const Uop *u) {  // 反汇编，用于流水线视图
  static char s[40];
  switch (u->kind) {
  case ALU:
    if (u->bimm) snprintf(s, sizeof s, "addi x%d,x%d,%d", u->rd, u->rs1, u->imm);
    else snprintf(s, sizeof s, "%s x%d,x%d,x%d", u->sub ? "sub" : "add",
                  u->rd, u->rs1, u->rs2);
    break;
  case MUL: snprintf(s, sizeof s, "mul x%d,x%d,x%d", u->rd, u->rs1, u->rs2); break;
  case LW:  snprintf(s, sizeof s, "lw x%d,%d(x%d)", u->rd, u->imm, u->rs1); break;
  case SW:  snprintf(s, sizeof s, "sw x%d,%d(x%d)", u->rs2, u->imm, u->rs1); break;
  case BEQ: snprintf(s, sizeof s, "beq x%d,x%d,%+d", u->rs1, u->rs2, u->imm); break;
  case JAL: snprintf(s, sizeof s, "jal x%d,%+d", u->rd, u->imm); break;
  case CSR: snprintf(s, sizeof s, "csrrw x%d,0x%x,x%d", u->rd, u->imm, u->rs1); break;
  case MRET: snprintf(s, sizeof s, "mret"); break;
  default:  snprintf(s, sizeof s, u->cause == 11 ? "ecall" : "illegal"); break;
  }
  return s;
}

// 每行是一条动态指令，每列是一个周期。字母表示指令此刻所处的阶段：
// F 取指，R 重命名，I 发射，X 执行，W 写回，C 提交；点号表示在队列里等待，# 表示被冲刷。
void show_trace(void) {
  int n = nseq < MAXI ? nseq : MAXI, c1 = cycle < MAXC - 1 ? cycle : MAXC - 1;
  printf("%-22s", "");
  for (int c = 1; c <= c1; c++) putchar(c % 10 == 0 ? '0' + c / 10 % 10 : ' ');
  printf("\n%-22s", "cycle");
  for (int c = 1; c <= c1; c++) putchar('0' + c % 10);
  putchar('\n');
  for (int s = 0; s < n; s++) {
    int first = 0, last = 0;
    for (int c = 1; c <= c1; c++) if (tl[s][c]) { if (!first) first = c; last = c; }
    printf("%-22s", dis(&logged[s]));
    for (int c = 1; c <= c1; c++)
      putchar(tl[s][c] ? tl[s][c] : (c > first && c < last) ? '.' : ' ');
    putchar('\n');
  }
}
