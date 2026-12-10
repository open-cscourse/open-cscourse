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

// 四组流水线寄存器。每条指令都带着它所属线程的编号 tid，
// 这样每一级都知道该读哪一套寄存器，写回时也知道该写哪一套。
typedef struct { int live; uint32_t tid, pc, inst; } IFID;
typedef struct {
  int live; uint32_t tid, pc, ra, rb, imm; Ctrl c; int sub; uint32_t rd, rs1, rs2;
} IDEX;
typedef struct { int live; uint32_t tid, pc, res, sdata; Ctrl c; uint32_t rd; } EXMEM;
typedef struct { int live; uint32_t tid, wb; Ctrl c; uint32_t rd; } MEMWB;

// 一次还没有返回的 lw，每个线程各有一份。数据要等到 ready 这个周期才能写进寄存器。
typedef struct { int live; uint32_t rd, val; long ready; } Pend;

// 前递选择器。同一个线程的两条相邻指令相隔两个周期，所以只需要从 MEM/WB 一路取数。
static uint32_t fwd(uint32_t r, uint32_t v, MEMWB m) {
  if (r != 0 && m.c.regwen && m.rd == r) return m.wb;
  return v;
}

static IFID ifid;
static IDEX idex;
static EXMEM exmem;
static MEMWB memwb;
static Pend pend[NT];

void step(void) {
  IFID f = ifid; IDEX d = idex; EXMEM e = exmem; MEMWB m = memwb;

  // 数据返回：写进该线程的寄存器堆，线程恢复取指
  for (int t = 0; t < NT; t++)
    if (pend[t].live && cycle >= pend[t].ready) {
      if (pend[t].rd) x[t][pend[t].rd] = pend[t].val;
      pend[t].live = 0;
      done = cycle + 1;
    }

  // WB：写回到指令所属线程的寄存器堆
  if (m.c.regwen && m.rd != 0) x[m.tid][m.rd] = m.wb;
  if (m.live) { retired++; done = cycle + 1; }

  // MEM：lw 在这里发现缺失。只作废它所在线程更年轻的指令，别的线程的指令不受影响。
  uint32_t rdata = DMEM(e.res);
  if (e.c.memrw) DMEM(e.res) = e.sdata;
  int miss = e.live && e.c.wbsel == WB_MEM;
  if (miss) { pend[e.tid] = (Pend){ 1, e.rd, rdata, cycle + lat }; pc[e.tid] = e.pc + 4; }
  memwb = (MEMWB){ e.live, e.tid, e.c.wbsel == WB_MEM ? rdata : e.res, e.c, e.rd };
  if (miss) memwb.c.regwen = 0;

  // EX：ALU、分支判断。不再需要从 EX/MEM 前递，也不需要检测 load-use 冒险。
  uint32_t ra = fwd(d.rs1, d.ra, m), rb = fwd(d.rs2, d.rb, m);
  uint32_t a = d.c.asel ? d.pc : ra;
  uint32_t b = d.c.bsel ? d.imm : rb;
  uint32_t alu = d.sub ? a - b : a + b;
  int killd = miss && d.tid == e.tid;              // EX 级的指令是否属于缺失的线程
  int taken = !killd && (d.c.jump || (d.c.branch && ra == rb));
  exmem = killd ? (EXMEM){0}
                : (EXMEM){ d.live, d.tid, d.pc, d.c.wbsel == WB_PC4 ? d.pc + 4 : alu, rb, d.c, d.rd };

  // ID：译码、按线程编号读寄存器堆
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
  // 缺失的 lw 或成立的分支，只作废自己所在线程里更年轻的指令
  int killf = (miss && f.tid == e.tid) || (taken && f.tid == d.tid);
  if (killf) idex = (IDEX){0};
  else idex = (IDEX){ f.live, f.tid, f.pc, x[f.tid][rs1], x[f.tid][rs2], imm, c, sub, rd, rs1, rs2 };

  // IF：每个周期轮到一个线程取指，线程按编号轮流。轮到的线程如果正在等数据，这个周期就空着。
  int t = cycle % NT;
  ifid = (IFID){0};
  if (t < nthreads && !pend[t].live && !(taken && d.tid == (uint32_t)t)) {
    uint32_t w = imem[pc[t] / 4];
    ifid = (IFID){ w != 0 && w != HALT, t, pc[t], w };
    pc[t] += 4;
  }
  if (taken) pc[d.tid] = alu;
  cycle++;
}
