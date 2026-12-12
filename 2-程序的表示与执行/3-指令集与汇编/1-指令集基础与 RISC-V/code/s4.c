// 第 4 步：同一段程序，在不同的编码预算下要花多少条指令、多少字节。这一步不执行指令，
// 只按各种参数把装进来的程序重新算一遍账。
#include "isa.h"

// 一条 32 位指令的预算这样分，7 位给操作码、3 位给 funct3，
// 每个寄存器字段 w 位，剩下的归立即数。
// 取 w 为 5 时算出 12，正是 RV32I 的 I 型立即数位宽。
static int immbits(int w) { return 32 - 7 - 3 - 2 * w; }

static int fits(int32_t v, int bits) {                       // v 装得进 bits 位的补码吗
  return v >= -(1 << (bits - 1)) && v < (1 << (bits - 1));
}

// 程序里第 i 条指令带的立即数，以及它属于哪一种格式。返回 0 表示这条指令不带立即数。
static int imm_of(int i, int32_t *v) {
  uint32_t inst = mem[i], op = BITS(inst, 6, 0), rd = BITS(inst, 11, 7);
  if (op == 0x13 || op == 0x03) { *v = SEXT(BITS(inst, 31, 20), 12); return 1; }
  if (op == 0x23) { *v = SEXT(BITS(inst, 31, 25) << 5 | rd, 12); return 1; }
  if (op == 0x63) { *v = SEXT(BITS(inst, 31, 31) << 12 | BITS(inst, 7, 7) << 11 |
                              BITS(inst, 30, 25) << 5 | BITS(inst, 11, 8) << 1, 13); return 1; }
  return 0;
}

// 在给定的立即数位宽下，这段程序要花多少条指令。装不下的常数要多用一条指令才能凑出来，
// 其中 lui 与紧跟着的 addi 本来就是一对，它们装的那个常数够小时反而能并成一条。
static int cost(int bits) {
  int n = 0;
  for (int i = 0; i < nprog; i++) {
    int32_t v;
    if (BITS(mem[i], 6, 0) == 0x37 && i + 1 < nprog && BITS(mem[i + 1], 6, 0) == 0x13 &&
        BITS(mem[i], 11, 7) == BITS(mem[i + 1], 11, 7) &&
        BITS(mem[i], 11, 7) == BITS(mem[i + 1], 19, 15)) {
      v = (int32_t)(mem[i] & 0xfffff000) + SEXT(BITS(mem[i + 1], 31, 20), 12);
      n += fits(v, bits) ? 1 : 2;
      i++;
    } else if (imm_of(i, &v)) n += fits(v, bits) ? 1 : 2;
    else n += 1;
  }
  return n;
}

// 这条指令有没有一个 16 位的压缩形式。下面实现的是 Zca 扩展里最常用的那几条规则，
// 寄存器字段只有 3 位的几条指令，操作数必须落在 x8 到 x15 这 8 个寄存器里。
static int compressible(uint32_t inst) {
  uint32_t op = BITS(inst, 6, 0), f3 = BITS(inst, 14, 12);
  uint32_t rd = BITS(inst, 11, 7), rs1 = BITS(inst, 19, 15), rs2 = BITS(inst, 24, 20);
  int32_t immI = SEXT(BITS(inst, 31, 20), 12);
  int32_t immS = SEXT(BITS(inst, 31, 25) << 5 | rd, 12);
  int32_t immB = SEXT(BITS(inst, 31, 31) << 12 | BITS(inst, 7, 7) << 11 |
                      BITS(inst, 30, 25) << 5 | BITS(inst, 11, 8) << 1, 13);
  int32_t immJ = SEXT(BITS(inst, 31, 31) << 20 | BITS(inst, 19, 12) << 12 |
                      BITS(inst, 20, 20) << 11 | BITS(inst, 30, 21) << 1, 21);
  int srd = rd >= 8 && rd <= 15, srs1 = rs1 >= 8 && rs1 <= 15;   // 只编得出 x8 到 x15
  int srs2 = rs2 >= 8 && rs2 <= 15;
  switch (op) {
    case 0x13: return rd && fits(immI, 6) && (rs1 == 0 || rs1 == rd);  // c.li, c.addi
    case 0x33: return rd && rs2 && BITS(inst, 30, 30) == 0 &&
                      (rs1 == 0 || rs1 == rd);                          // c.mv 与 c.add
    case 0x37: return rd && rd != 2 && fits(SEXT(BITS(inst, 31, 12), 20), 6);   // c.lui
    case 0x03: return srd && srs1 && immI >= 0 && immI <= 124 && immI % 4 == 0;  // c.lw
    case 0x23: return srs2 && srs1 && immS >= 0 && immS <= 124 && immS % 4 == 0; // c.sw
    case 0x63: return srs1 && rs2 == 0 && f3 <= 1 && fits(immB, 9);  // c.beqz 与 c.bnez
    case 0x6f: return rd == 0 && fits(immJ, 12);                 // c.j
    default: return 0;
  }
}

void setup(void) {
  int c = 0;
  for (int i = 0; i < nprog; i++) c += compressible(mem[i]);
  printf("nprog=%d regs8=%d/%d regs32=%d/%d regs64=%d/%d comp=%d/%d cbytes=%d\n",
         nprog, cost(immbits(3)), cost(immbits(3)) * 4, cost(immbits(5)), cost(immbits(5)) * 4,
         cost(immbits(6)), cost(immbits(6)) * 4, c, nprog, (nprog - c) * 4 + c * 2);
}

void step(void) {                      // 这一步只算账，不执行指令
  stop = 1;
  why = "analysis";
}

void dump(void) {
}
