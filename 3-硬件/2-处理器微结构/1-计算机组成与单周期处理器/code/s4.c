#include "machine.h"

void step(void) {
  uint32_t inst = imem[pc / 4];
  uint32_t op  = BITS(inst, 6, 0);    // 0x33 add  0x13 addi  0x03 lw  0x23 sw
  uint32_t rd  = BITS(inst, 11, 7);
  uint32_t rs1 = BITS(inst, 19, 15);
  uint32_t rs2 = BITS(inst, 24, 20);
  uint32_t immI = SEXT(BITS(inst, 31, 20), 12);
  uint32_t immS = SEXT(BITS(inst, 31, 25) << 5 | BITS(inst, 11, 7), 12);

  // 控制信号
  int immsel = (op == 0x23);          // 0 选 I 型立即数，1 选 S 型
  int bsel   = (op != 0x33);          // 只有 add 用第二个寄存器
  int memrw  = (op == 0x23);          // 1 表示写数据存储器
  int wbsel  = (op == 0x03);          // 0 写回 ALU 结果，1 写回读出的数据
  int regwen = (op != 0x23);          // sw 不写寄存器

  // 数据通路
  uint32_t imm = immsel ? immS : immI;
  uint32_t a = x[rs1];
  uint32_t b = bsel ? imm : x[rs2];
  uint32_t alu = a + b;               // 对 lw、sw 来说，这就是访存地址
  uint32_t rdata = DMEM(alu);         // 读口总在读，用不用由 WBSel 决定
  if (memrw) DMEM(alu) = x[rs2];
  uint32_t wb = wbsel ? rdata : alu;
  if (regwen && rd != 0) x[rd] = wb;
  pc = pc + 4;
}
