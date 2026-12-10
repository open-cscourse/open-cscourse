#include "machine.h"

void step(void) {
  uint32_t inst = imem[pc / 4];       // 取指
  uint32_t rd  = BITS(inst, 11, 7);   // 译码：拆出三个寄存器编号
  uint32_t rs1 = BITS(inst, 19, 15);
  uint32_t rs2 = BITS(inst, 24, 20);
  uint32_t a = x[rs1], b = x[rs2];    // 寄存器堆的两个读口
  uint32_t alu = a + b;               // ALU
  if (rd != 0) x[rd] = alu;           // 寄存器堆的写口；x0 恒为 0
  pc = pc + 4;
}
