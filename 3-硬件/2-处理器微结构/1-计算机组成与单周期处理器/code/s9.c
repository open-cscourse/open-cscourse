// 多周期、微程序控制的处理器。step() 执行一个时钟周期，也就是一条微指令。
// 这台机器只有一块存储器（指令和数据都放在 imem 里），只有一个 ALU。
#include "machine.h"
#define MEM(a) imem[(a) / 4 % 1024]

enum { A_PC, A_OLDPC, A_REG };                 // ALU 的 A 输入
enum { B_4, B_IMM, B_REG };                    // ALU 的 B 输入
enum { IMM_I, IMM_S, IMM_B, IMM_J };
enum { ADD, FUNCT };                           // ALU 做加法 / 由 funct7 决定加减
enum { PC_KEEP, PC_ALU, PC_IF_EQ };            // PC 不写 / 写 ALU 结果 / A==B 时写 ALUOut
enum { WB_NONE, WB_ALU, WB_MDR, WB_PC };    // 写回寄存器的来源
enum { FETCH, DECODE, R_EX, R_WB, ADDI_EX, LW_ADDR, LW_MEM, LW_WB,
       SW_ADDR, SW_MEM, BEQ, JAL, DISPATCH };  // 微地址；DISPATCH 表示按操作码分派

typedef struct {
  unsigned irwrite : 1, abwrite : 1, asrc : 2, bsrc : 2, immsel : 2, alusel : 1,
           pcwrite : 2, memread : 1, memwrite : 1, wb : 2, next : 4;
} MicroInst;

static const MicroInst store[] = {             // 控制存储器
  // irwrite、abwrite、asrc、bsrc、immsel、alusel、pcwrite、memread、memwrite、wb、next
  [FETCH]   = { 1, 0, A_PC,    B_4,   IMM_I, ADD,   PC_ALU,   0, 0, WB_NONE, DECODE },
  [DECODE]  = { 0, 1, A_OLDPC, B_IMM, IMM_B, ADD,   PC_KEEP,  0, 0, WB_NONE, DISPATCH },
  [R_EX]    = { 0, 0, A_REG,   B_REG, IMM_I, FUNCT, PC_KEEP,  0, 0, WB_NONE, R_WB },
  [R_WB]    = { 0, 0, A_PC,    B_4,   IMM_I, ADD,   PC_KEEP,  0, 0, WB_ALU,  FETCH },
  [ADDI_EX] = { 0, 0, A_REG,   B_IMM, IMM_I, ADD,   PC_KEEP,  0, 0, WB_NONE, R_WB },
  [LW_ADDR] = { 0, 0, A_REG,   B_IMM, IMM_I, ADD,   PC_KEEP,  0, 0, WB_NONE, LW_MEM },
  [LW_MEM]  = { 0, 0, A_PC,    B_4,   IMM_I, ADD,   PC_KEEP,  1, 0, WB_NONE, LW_WB },
  [LW_WB]   = { 0, 0, A_PC,    B_4,   IMM_I, ADD,   PC_KEEP,  0, 0, WB_MDR,  FETCH },
  [SW_ADDR] = { 0, 0, A_REG,   B_IMM, IMM_S, ADD,   PC_KEEP,  0, 0, WB_NONE, SW_MEM },
  [SW_MEM]  = { 0, 0, A_PC,    B_4,   IMM_I, ADD,   PC_KEEP,  0, 1, WB_NONE, FETCH },
  [BEQ]     = { 0, 0, A_PC,    B_4,   IMM_I, ADD,   PC_IF_EQ, 0, 0, WB_NONE, FETCH },
  [JAL]     = { 0, 0, A_OLDPC, B_IMM, IMM_J, ADD,   PC_ALU,   0, 0, WB_PC,   FETCH },
};

static const uint8_t dispatch[128] = {         // 分派表，由操作码查出该指令的第一条微指令
  [0x33] = R_EX, [0x13] = ADDI_EX, [0x03] = LW_ADDR,
  [0x23] = SW_ADDR, [0x63] = BEQ, [0x6f] = JAL,
};

uint32_t upc = FETCH;                           // 微程序计数器
uint32_t ir, oldpc, ra, rb, aluout, mdr;       // 程序员看不见的中间寄存器

void step(void) {
  MicroInst u = store[upc];
  // ---- 组合部分，根据当前状态算出这一拍的各个值 ----
  uint32_t rd = BITS(ir, 11, 7), rs1 = BITS(ir, 19, 15), rs2 = BITS(ir, 24, 20);
  uint32_t imm =
    u.immsel == IMM_I ? SEXT(BITS(ir, 31, 20), 12) :
    u.immsel == IMM_S ? SEXT(BITS(ir, 31, 25) << 5 | BITS(ir, 11, 7), 12) :
    u.immsel == IMM_B ? SEXT(BITS(ir, 31, 31) << 12 | BITS(ir, 7, 7) << 11 |
                             BITS(ir, 30, 25) << 5  | BITS(ir, 11, 8) << 1, 13) :
                        SEXT(BITS(ir, 31, 31) << 20 | BITS(ir, 19, 12) << 12 |
                             BITS(ir, 20, 20) << 11 | BITS(ir, 30, 21) << 1, 21);
  uint32_t a = u.asrc == A_PC ? pc : u.asrc == A_OLDPC ? oldpc : ra;
  uint32_t b = u.bsrc == B_4 ? 4 : u.bsrc == B_IMM ? imm : rb;
  int sub = (u.alusel == FUNCT && BITS(ir, 30, 30));
  uint32_t alu = sub ? a - b : a + b;
  uint32_t wbval = u.wb == WB_ALU ? aluout : u.wb == WB_MDR ? mdr : pc;
  uint32_t memout = MEM(u.irwrite ? pc : aluout);   // 同一块存储器，地址来自 PC 或 ALUOut
  uint32_t next = u.next == DISPATCH ? dispatch[BITS(ir, 6, 0)] : u.next;

  // ---- 时钟沿到来，所有状态同时更新 ----
  if (u.memwrite) MEM(aluout) = rb;
  if (u.memread) mdr = memout;
  if (u.irwrite) { ir = memout; oldpc = pc; }
  if (u.abwrite) { ra = x[rs1]; rb = x[rs2]; }
  if (u.wb != WB_NONE && rd != 0) x[rd] = wbval;
  if (u.pcwrite == PC_ALU || (u.pcwrite == PC_IF_EQ && ra == rb))
    pc = u.pcwrite == PC_ALU ? alu : aluout;
  aluout = alu;                                    // ALUOut 每拍都锁存 ALU 结果
  upc = next;
}
