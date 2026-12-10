#include "machine.h"

void step(void) {
  uint32_t inst = imem[pc / 4];
  uint32_t op  = BITS(inst, 6, 0);    // 操作码 0x33 表示 add，0x13 表示 addi
  uint32_t rd  = BITS(inst, 11, 7);
  uint32_t rs1 = BITS(inst, 19, 15);
  uint32_t rs2 = BITS(inst, 24, 20);
  uint32_t imm = SEXT(BITS(inst, 31, 20), 12);   // 立即数生成（I 型）

  int bsel = (op == 0x13);            // 控制信号 BSel，执行 addi 时选立即数

  uint32_t a = x[rs1];
  uint32_t b = bsel ? imm : x[rs2];   // 选择器 BSel
  uint32_t alu = a + b;
  if (rd != 0) x[rd] = alu;
  pc = pc + 4;
}
