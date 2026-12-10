#include "mt.h"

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

// 四组流水线寄存器，与流水线小节相同，只有 EX/MEM 多了一个 pc，供访存缺失时重新取指用。
typedef struct { int live; uint32_t pc, inst; } IFID;
typedef struct {
  int live; uint32_t pc, ra, rb, imm; Ctrl c; int sub; uint32_t rd, rs1, rs2;
} IDEX;
typedef struct { int live; uint32_t pc, res, sdata; Ctrl c; uint32_t rd; } EXMEM;
typedef struct { int live; uint32_t wb; Ctrl c; uint32_t rd; } MEMWB;

// 一次还没有返回的 lw。数据已经读出来了，但要等到 ready 这个周期才能写进寄存器；
// 在此之前，发出这次访存的线程不再取指。
typedef struct { int live; uint32_t rd, val; long ready; } Pend;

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
static Pend pend;

void step(void) {
  IFID f = ifid; IDEX d = idex; EXMEM e = exmem; MEMWB m = memwb;

  // 数据返回：写进寄存器堆，线程恢复取指
  if (pend.live && cycle >= pend.ready) {
    if (pend.rd) x[0][pend.rd] = pend.val;
    pend.live = 0;
    done = cycle + 1;
  }

  // WB
  if (m.c.regwen && m.rd != 0) x[0][m.rd] = m.wb;
  if (m.live) { retired++; done = cycle + 1; }

  // MEM：lw 在这里发现缺失。数据存储器的内容立刻读出，但寄存器要等 lat 个周期之后才能写；
  // 它后面已经进入流水线的指令统统作废，PC 退回 lw 的下一条，等数据回来再重新取指。
  uint32_t rdata = DMEM(e.res);
  if (e.c.memrw) DMEM(e.res) = e.sdata;
  int miss = e.live && e.c.wbsel == WB_MEM;
  if (miss) { pend = (Pend){ 1, e.rd, rdata, cycle + lat }; pc[0] = e.pc + 4; }
  memwb = (MEMWB){ e.live, e.c.wbsel == WB_MEM ? rdata : e.res, e.c, e.rd };
  if (miss) memwb.c.regwen = 0;                   // lw 不再经过写回级写寄存器

  // EX：ALU、分支判断。缺失的 lw 后面的指令已经作废，不能再改变 PC。
  uint32_t ra = fwd(d.rs1, d.ra, e, m), rb = fwd(d.rs2, d.rb, e, m);
  uint32_t a = d.c.asel ? d.pc : ra;
  uint32_t b = d.c.bsel ? d.imm : rb;
  uint32_t alu = d.sub ? a - b : a + b;
  int taken = !miss && (d.c.jump || (d.c.branch && ra == rb));
  exmem = (EXMEM){ d.live, d.pc, d.c.wbsel == WB_PC4 ? d.pc + 4 : alu, rb, d.c, d.rd };
  if (miss) exmem = (EXMEM){0};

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
  if (stall || taken || miss) idex = (IDEX){0};   // 停顿或冲刷时，向 EX 级送一个气泡
  else idex = (IDEX){ f.live, f.pc, x[0][rs1], x[0][rs2], imm, c, sub, rd, rs1, rs2 };

  // IF：顺序取指。分支成立或访存缺失时，已经取进来的指令被冲刷；
  // 线程在等待数据期间不取指。停顿时 IF/ID 和 PC 都保持不变。
  if (miss) ifid = (IFID){0};
  else if (taken) { ifid = (IFID){0}; pc[0] = alu; }
  else if (pend.live) ifid = (IFID){0};
  else if (!stall) {
    uint32_t w = imem[pc[0] / 4];
    ifid = (IFID){ w != 0 && w != HALT, pc[0], w };
    pc[0] += 4;
  }
  cycle++;
}
