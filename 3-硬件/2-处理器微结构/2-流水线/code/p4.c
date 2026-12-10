#include "machine.h"

enum { IMM_I, IMM_S, IMM_B, IMM_J };       // ImmSel
enum { WB_ALU, WB_MEM, WB_PC4 };           // WBSel
enum { ALU_ADD, ALU_FUNCT };               // ALUSel 选择固定做加法，或由 funct7 决定加减

typedef struct {                           // 一条微指令就是一组控制信号
  unsigned immsel : 2, asel : 1, bsel : 1, alusel : 1,
           memrw : 1, regwen : 1, wbsel : 2, branch : 1, jump : 1;
} Ctrl;

static const Ctrl rom[128] = {             // 控制存储器，与单周期处理器完全相同
  //         immsel  asel bsel alusel     memrw regwen wbsel   branch jump
  [0x33] = { IMM_I,  0,   0,   ALU_FUNCT, 0,    1,     WB_ALU, 0,     0 },  // add, sub
  [0x13] = { IMM_I,  0,   1,   ALU_ADD,   0,    1,     WB_ALU, 0,     0 },  // addi
  [0x03] = { IMM_I,  0,   1,   ALU_ADD,   0,    1,     WB_MEM, 0,     0 },  // lw
  [0x23] = { IMM_S,  0,   1,   ALU_ADD,   1,    0,     WB_ALU, 0,     0 },  // sw
  [0x63] = { IMM_B,  1,   1,   ALU_ADD,   0,    0,     WB_ALU, 1,     0 },  // beq
  [0x6f] = { IMM_J,  1,   1,   ALU_ADD,   0,    1,     WB_PC4, 0,     1 },  // jal
};

// 四组流水线寄存器。live 为 1 表示其中是一条真正的指令，为 0 表示是一个气泡；
// 全部清零的结构体就是气泡，它的控制信号全为 0，不会改变任何状态。
typedef struct { int live; uint32_t pc, inst; } IFID;
typedef struct {
  int live; uint32_t pc, ra, rb, imm; Ctrl c; int sub; uint32_t rd, rs1, rs2;
} IDEX;
typedef struct { int live; uint32_t res, sdata; Ctrl c; uint32_t rd; } EXMEM;
typedef struct { int live; uint32_t wb; Ctrl c; uint32_t rd; } MEMWB;

// 前递选择器：r 是要读的寄存器编号，v 是译码级读出的旧值。
// 如果更早的指令还没写回但已经算出了结果，就直接取它的结果，更近的指令优先。
static uint32_t fwd(uint32_t r, uint32_t v, EXMEM e, MEMWB m) {
  if (r != 0 && e.c.regwen && e.rd == r) return e.res;     // 来自 EX/MEM 寄存器
  if (r != 0 && m.c.regwen && m.rd == r) return m.wb;      // 来自 MEM/WB 寄存器
  return v;
}

// 控制信号为 c、目的寄存器为 rd 的指令，是否会写寄存器 r。
static int writes(Ctrl c, uint32_t rd, uint32_t r) { return c.regwen && rd != 0 && rd == r; }

static IFID ifid;
static IDEX idex;
static EXMEM exmem;
static MEMWB memwb;

void step(void) {
  // 本周期开始时各流水线寄存器的值。各级都从这份副本读，把新值写进真正的寄存器，
  // 因此五级之间互不干扰，和硬件里所有寄存器在时钟沿同时更新是一致的。
  IFID f = ifid; IDEX d = idex; EXMEM e = exmem; MEMWB m = memwb;

  // WB：寄存器堆在前半个周期写入，所以后面的译码级在同一个周期里就能读到新值
  if (m.c.regwen && m.rd != 0) x[m.rd] = m.wb;
  retired += m.live;

  // MEM：访问数据存储器，并在这一级选出最终写回寄存器的值
  uint32_t rdata = DMEM(e.res);
  if (e.c.memrw) DMEM(e.res) = e.sdata;
  memwb = (MEMWB){ e.live, e.c.wbsel == WB_MEM ? rdata : e.res, e.c, e.rd };

  // EX：ALU、分支判断
  uint32_t ra = fwd(d.rs1, d.ra, e, m), rb = fwd(d.rs2, d.rb, e, m);
  uint32_t a = d.c.asel ? d.pc : ra;
  uint32_t b = d.c.bsel ? d.imm : rb;
  uint32_t alu = d.sub ? a - b : a + b;
  int taken = d.c.jump || (d.c.branch && ra == rb);
  exmem = (EXMEM){ d.live, d.c.wbsel == WB_PC4 ? d.pc + 4 : alu, rb, d.c, d.rd };

  // ID：译码、读寄存器堆、查控制存储器、生成立即数
  uint32_t inst = f.inst;
  Ctrl c = rom[BITS(inst, 6, 0)];
  uint32_t rd = BITS(inst, 11, 7), rs1 = BITS(inst, 19, 15), rs2 = BITS(inst, 24, 20);
  uint32_t imm =
    c.immsel == IMM_I ? SEXT(BITS(inst, 31, 20), 12) :
    c.immsel == IMM_S ? SEXT(BITS(inst, 31, 25) << 5 | BITS(inst, 11, 7), 12) :
    c.immsel == IMM_B ? SEXT(BITS(inst, 31, 31) << 12 | BITS(inst, 7, 7) << 11 |
                             BITS(inst, 30, 25) << 5  | BITS(inst, 11, 8) << 1, 13) :
                        SEXT(BITS(inst, 31, 31) << 20 | BITS(inst, 19, 12) << 12 |
                             BITS(inst, 20, 20) << 11 | BITS(inst, 30, 21) << 1, 21);
  int sub = (c.alusel == ALU_FUNCT && BITS(inst, 30, 30));

  // 冒险检测：EX 级是 lw，而本条指令要读它的目标寄存器，就停顿一个周期
  int use1 = !c.asel || c.branch;                 // 这条指令是否真的读 rs1
  int use2 = !c.bsel || c.memrw || c.branch;      // 是否真的读 rs2
  int stall = d.c.wbsel == WB_MEM && ((use1 && writes(d.c, d.rd, rs1)) ||
                                      (use2 && writes(d.c, d.rd, rs2)));
  if (stall || taken) idex = (IDEX){0};           // 停顿或冲刷时，向 EX 级送一个气泡
  else idex = (IDEX){ f.live, f.pc, x[rs1], x[rs2], imm, c, sub, rd, rs1, rs2 };

  // IF：默认预测不跳转，一直顺序取指；EX 级发现要跳转时，把已经取进来的两条指令冲刷掉。
  // 停顿时 IF/ID 和 PC 都保持不变，下个周期重新译码同一条指令。
  if (taken) { ifid = (IFID){0}; pc = alu; }
  else if (!stall) { ifid = (IFID){ 1, pc, imem[pc / 4] }; pc = pc + 4; }
}
