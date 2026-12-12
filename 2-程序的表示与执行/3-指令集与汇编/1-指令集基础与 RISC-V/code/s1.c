// 第 1 步：同一个状态机的另一种实现。每条指令只译码一次，译出的内部形式缓存下来反复使用。
#include "isa.h"

enum { ALU, ADDI, LUI, AUIPC, LW, SW, BR, JAL, BAD };   // 这个实现自己用的内部操作码

typedef struct {                       // 译码一次得到的内部形式，手册里没有它
  uint8_t op, rd, rs1, rs2, alt;       // alt 区分 add 与 sub、beq 与 bne
  int32_t imm;                         // 立即数已经拼好、符号扩展好
} Op;

static Op code[MEMWORDS];              // 以字地址为下标的译码缓存
static uint8_t done[MEMWORDS];         // 这个字是否已经译过码
static long decoded;                   // 一共译码了多少次，它远小于执行的指令条数

static Op decode(uint32_t inst) {
  Op o = { BAD, 0, 0, 0, 0, 0 };
  o.rd = BITS(inst, 11, 7); o.rs1 = BITS(inst, 19, 15); o.rs2 = BITS(inst, 24, 20);
  o.alt = BITS(inst, 30, 30);
  switch (BITS(inst, 6, 0)) {
    case 0x33: o.op = ALU; break;
    case 0x13: o.op = ADDI; o.imm = SEXT(BITS(inst, 31, 20), 12); break;
    case 0x37: o.op = LUI; o.imm = (int32_t)(inst & 0xfffff000); break;
    case 0x17: o.op = AUIPC; o.imm = (int32_t)(inst & 0xfffff000); break;
    case 0x03: o.op = LW; o.imm = SEXT(BITS(inst, 31, 20), 12); break;
    case 0x23: o.op = SW; o.imm = SEXT(BITS(inst, 31, 25) << 5 | o.rd, 12); break;
    case 0x63: o.op = BR; o.alt = BITS(inst, 14, 12);
      o.imm = SEXT(BITS(inst, 31, 31) << 12 | BITS(inst, 7, 7) << 11 |
                   BITS(inst, 30, 25) << 5 | BITS(inst, 11, 8) << 1, 13); break;
    case 0x6f: o.op = JAL;
      o.imm = SEXT(BITS(inst, 31, 31) << 20 | BITS(inst, 19, 12) << 12 |
                   BITS(inst, 20, 20) << 11 | BITS(inst, 30, 21) << 1, 21); break;
  }
  return o;
}

void step(void) {
  uint32_t w = pc / 4 % MEMWORDS;
  if (!done[w]) { code[w] = decode(MEM(pc)); done[w] = 1; decoded++; }  // 只在第一次译码
  Op o = code[w];                                            // 以后每次只取出译好的形式
  uint32_t here = pc, a = x[o.rs1], b = x[o.rs2];
  pc = here + 4;
  switch (o.op) {
    case ALU: if (o.rd) x[o.rd] = o.alt ? a - b : a + b; break;
    case ADDI: if (o.rd) x[o.rd] = a + o.imm; break;
    case LUI: if (o.rd) x[o.rd] = (uint32_t)o.imm; break;
    case AUIPC: if (o.rd) x[o.rd] = here + o.imm; break;
    case LW: if (o.rd) x[o.rd] = MEM(a + o.imm); break;
    case SW: MEM(a + o.imm) = b; break;
    case BR: if (o.alt ? a != b : a == b) pc = here + o.imm; break;
    case JAL: if (o.rd) x[o.rd] = here + 4; pc = here + o.imm; break;
    default: stop = 1; why = "illegal";
  }
}

void setup(void) {
}

void dump(void) {
  printf(" decoded=%ld", decoded);      // 译码的次数，用来对照执行的指令条数
}
