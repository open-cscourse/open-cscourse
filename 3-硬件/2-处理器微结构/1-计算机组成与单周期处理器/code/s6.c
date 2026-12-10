#include "machine.h"

void step(void) {
  uint32_t inst = imem[pc / 4];
  uint32_t op  = BITS(inst, 6, 0);    // 新增 0x6f jal
  uint32_t rd  = BITS(inst, 11, 7);
  uint32_t rs1 = BITS(inst, 19, 15);
  uint32_t rs2 = BITS(inst, 24, 20);
  uint32_t immI = SEXT(BITS(inst, 31, 20), 12);
  uint32_t immS = SEXT(BITS(inst, 31, 25) << 5 | BITS(inst, 11, 7), 12);
  uint32_t immB = SEXT(BITS(inst, 31, 31) << 12 | BITS(inst, 7, 7) << 11 |
                       BITS(inst, 30, 25) << 5  | BITS(inst, 11, 8) << 1, 13);
  uint32_t immJ = SEXT(BITS(inst, 31, 31) << 20 | BITS(inst, 19, 12) << 12 |
                       BITS(inst, 20, 20) << 11 | BITS(inst, 30, 21) << 1, 21);
  int breq = (x[rs1] == x[rs2]);

  // 控制信号
  int immsel = op == 0x23 ? 1 : op == 0x63 ? 2     // I/S/B/J
             : op == 0x6f ? 3 : 0;
  int asel   = (op == 0x63 || op == 0x6f);
  int bsel   = (op != 0x33);
  int memrw  = (op == 0x23);
  int wbsel  = op == 0x03 ? 1 : op == 0x6f ? 2 : 0;  // ALU / 读出数据 / PC+4
  int regwen = (op != 0x23 && op != 0x63);
  int pcsel  = (op == 0x63 && breq) || op == 0x6f;

  // 数据通路
  uint32_t imms[] = { immI, immS, immB, immJ };
  uint32_t imm = imms[immsel];
  uint32_t a = asel ? pc : x[rs1];
  uint32_t b = bsel ? imm : x[rs2];
  uint32_t alu = a + b;
  uint32_t rdata = DMEM(alu);
  if (memrw) DMEM(alu) = x[rs2];
  uint32_t wbs[] = { alu, rdata, pc + 4 };   // 三选一的选择器 WBSel
  uint32_t wb = wbs[wbsel];
  if (regwen && rd != 0) x[rd] = wb;
  pc = pcsel ? alu : pc + 4;
}
