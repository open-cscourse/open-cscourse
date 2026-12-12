// 第 0 步：把指令集直接写成一个状态机。取指、译码、执行、更新 PC，一条指令就是一次状态转移。
#include "isa.h"

void step(void) {
  uint32_t inst = MEM(pc);                                   // 取指
  uint32_t op = BITS(inst, 6, 0), f3 = BITS(inst, 14, 12);   // 译码
  uint32_t rd = BITS(inst, 11, 7), rs1 = BITS(inst, 19, 15), rs2 = BITS(inst, 24, 20);
  uint32_t a = x[rs1], b = x[rs2];
  int32_t immI = SEXT(BITS(inst, 31, 20), 12);
  int32_t immS = SEXT(BITS(inst, 31, 25) << 5 | rd, 12);
  int32_t immB = SEXT(BITS(inst, 31, 31) << 12 | BITS(inst, 7, 7) << 11 |
                      BITS(inst, 30, 25) << 5 | BITS(inst, 11, 8) << 1, 13);
  int32_t immJ = SEXT(BITS(inst, 31, 31) << 20 | BITS(inst, 19, 12) << 12 |
                      BITS(inst, 20, 20) << 11 | BITS(inst, 30, 21) << 1, 21);
  uint32_t immU = inst & 0xfffff000;                         // U 型的立即数就在高 20 位上
  uint32_t here = pc;                                        // 这条指令自己的地址
  pc = here + 4;                                             // 先按顺序更新，跳转指令再改写
  switch (op) {                                              // 执行
    case 0x33: if (rd) x[rd] = BITS(inst, 30, 30) ? a - b : a + b; break;  // add, sub
    case 0x13: if (rd) x[rd] = a + immI; break;                            // addi
    case 0x37: if (rd) x[rd] = immU; break;                                // lui
    case 0x17: if (rd) x[rd] = here + immU; break;                         // auipc
    case 0x03: if (rd) x[rd] = MEM(a + immI); break;                       // lw
    case 0x23: MEM(a + immS) = b; break;                                   // sw
    case 0x63: if (f3 ? a != b : a == b) pc = here + immB; break;          // beq, bne
    case 0x6f: if (rd) x[rd] = here + 4; pc = here + immJ; break;          // jal
    default: stop = 1; why = "illegal";          // 不认识的指令，解释器只能就地停下来
  }
}

void setup(void) {                               // 这一步不需要做任何准备
}

void dump(void) {                                // 这一步还没有新增的状态
}
