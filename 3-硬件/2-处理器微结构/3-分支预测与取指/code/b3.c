#include "machine.h"
#include "bp.h"

enum { IMM_I, IMM_S, IMM_B, IMM_J };       // ImmSel
enum { WB_ALU, WB_MEM, WB_PC4 };           // WBSel
enum { ALU_ADD, ALU_FUNCT };               // ALUSel 选择固定做加法，或由 funct7 决定加减

typedef struct {                           // 一条微指令就是一组控制信号
  unsigned valid : 1, sys : 1,             // 与单周期处理器相同，标记合法指令和 SYSTEM 类指令
           immsel : 2, asel : 1, bsel : 1, alusel : 1,
           memrw : 1, regwen : 1, wbsel : 2, branch : 1, jump : 1;
} Ctrl;

static const Ctrl rom[128] = {             // 控制存储器，与单周期处理器完全相同
  //        valid、sys、immsel、asel、bsel、alusel、memrw、regwen、wbsel、branch、jump
  [0x33] = { 1, 0, IMM_I, 0, 0, ALU_FUNCT, 0, 1, WB_ALU, 0, 0 },  // add, sub
  [0x13] = { 1, 0, IMM_I, 0, 1, ALU_ADD,   0, 1, WB_ALU, 0, 0 },  // addi
  [0x03] = { 1, 0, IMM_I, 0, 1, ALU_ADD,   0, 1, WB_MEM, 0, 0 },  // lw
  [0x23] = { 1, 0, IMM_S, 0, 1, ALU_ADD,   1, 0, WB_ALU, 0, 0 },  // sw
  [0x63] = { 1, 0, IMM_B, 1, 1, ALU_ADD,   0, 0, WB_ALU, 1, 0 },  // beq, bne, blt, bge
  [0x6f] = { 1, 0, IMM_J, 1, 1, ALU_ADD,   0, 1, WB_PC4, 0, 1 },  // jal
  [0x67] = { 1, 0, IMM_I, 0, 1, ALU_ADD,   0, 1, WB_PC4, 0, 1 },  // jalr
  [0x73] = { 1, 1, IMM_I, 0, 1, ALU_ADD,   0, 1, WB_ALU, 0, 0 },  // ecall, mret, csrrw
};

uint32_t mepc, mcause, mtvec;              // 控制状态寄存器（CSR）
enum { SYS_NONE, SYS_CSRRW, SYS_MRET };    // SYSTEM 类指令的种类

static uint32_t *csr_ptr(uint32_t csr) {
  return csr == 0x305 ? &mtvec : csr == 0x341 ? &mepc : csr == 0x342 ? &mcause : 0;
}

// 四组流水线寄存器。live 为 1 表示其中是一条真正的指令，为 0 表示是一个气泡；
// 全部清零的结构体就是气泡，它的控制信号全为 0，不会改变任何状态。
// cause 不为 0 表示这条指令引发了异常，随指令一路带到写回级再处理。
// steer 为 1 表示取指级在 BTB 里查到了这条指令，已经按 stgt 改变了取指方向。
// pnext 是前端为这条指令预测的下一条指令的地址，执行级算出真正的下一个地址后与它比较。
typedef struct { int live; uint32_t pc, inst; int steer; uint32_t stgt; } IFID;
typedef struct {
  int live; uint32_t pc, ra, rb, imm; Ctrl c; int sub; uint32_t rd, rs1, rs2;
  uint32_t cause; int sysop; uint32_t csr; uint32_t f3, pnext;
} IDEX;
typedef struct {
  int live; uint32_t pc, res, sdata; Ctrl c; uint32_t rd; uint32_t cause; int sysop;
} EXMEM;
typedef struct {
  int live; uint32_t pc, wb; Ctrl c; uint32_t rd; uint32_t cause; int sysop;
} MEMWB;

// 前递选择器：r 是要读的寄存器编号，v 是译码级读出的旧值。
// 如果更早的指令还没写回但已经算出了结果，就直接取它的结果，更近的指令优先。
static uint32_t fwd(uint32_t r, uint32_t v, EXMEM e, MEMWB m) {
  if (r != 0 && e.c.regwen && e.rd == r) return e.res;     // 来自 EX/MEM 寄存器
  if (r != 0 && m.c.regwen && m.rd == r) return m.wb;      // 来自 MEM/WB 寄存器
  return v;
}

// 分支目标缓冲（BTB）：直接映射，以指令地址的低位做下标，用完整的指令地址做标记。
// 里面只记录跳转过的控制转移指令和它们上一次跳转的目标。
#define BTB_N 16
typedef struct { int valid; uint32_t tag, target; } BTBEntry;
static BTBEntry btb[BTB_N];

// 返回地址栈（RAS）：调用时压入返回地址，返回时弹出。用循环缓冲区实现，满了以后覆盖最旧的项。
#define RAS_N 8
static uint32_t ras[RAS_N];
static unsigned top;                                // 只增不减的栈顶计数，下标是它对 RAS_N 取模
static void ras_push(uint32_t addr) { ras[top++ % RAS_N] = addr; }
static uint32_t ras_pop(void) { return ras[--top % RAS_N]; }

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

  // WB：异常在这里统一处理。指令走到这里，说明它前面的指令都已经完成
  int wbflush = 0; uint32_t wbtarget = 0;
  if (m.cause) {                                  // 这条指令引发了异常，它本身不改变任何状态
    mepc = m.pc; mcause = m.cause;
    wbflush = 1; wbtarget = mtvec;
  } else {
    if (m.c.regwen && m.rd != 0) x[m.rd] = m.wb;
    retired += m.live;
    if (m.sysop == SYS_MRET) { wbflush = 1; wbtarget = mepc; }
  }

  // MEM：若写回级刚刚发生了异常，这一级里更年轻的指令不能再写存储器
  uint32_t rdata = DMEM(e.res);
  if (e.c.memrw && !wbflush) DMEM(e.res) = e.sdata;
  memwb = (MEMWB){ e.live, e.pc, e.c.wbsel == WB_MEM ? rdata : e.res, e.c, e.rd,
                   e.cause, e.sysop };

  // EX：ALU、分支判断。csrrw 在这里读写 CSR，译码级已经保证它前面没有任何指令在流水线里
  uint32_t ra = fwd(d.rs1, d.ra, e, m), rb = fwd(d.rs2, d.rb, e, m);
  uint32_t a = d.c.asel ? d.pc : ra;
  uint32_t b = d.c.bsel ? d.imm : rb;
  uint32_t alu = d.sub ? a - b : a + b;
  int taken = d.c.jump || (d.c.branch && branch_cond(d.f3, ra, rb));
  uint32_t next = taken ? (alu & ~1u) : d.pc + 4;   // 这条指令真正的下一个地址
  int miss = d.live && next != d.pnext;             // 前端预测错了，要冲刷
  if (d.live && !wbflush && (d.c.branch || d.c.jump)) { ncontrol++; nmiss += miss; }
  if (d.live && !wbflush && d.c.branch)             // 分支确认之后，用真实的结果训练预测器
    bp->update(d.pc, taken);
  if (d.live && !wbflush && taken)                  // 跳转过的指令登记到 BTB，覆盖同一下标的旧项
    btb[d.pc / 4 % BTB_N] = (BTBEntry){ 1, d.pc, next };
  uint32_t res = d.c.wbsel == WB_PC4 ? d.pc + 4 : alu;
  if (d.sysop == SYS_CSRRW) {
    uint32_t *r = csr_ptr(d.csr), old = *r;
    *r = ra;
    res = old;
  }
  exmem = (EXMEM){ d.live, d.pc, res, rb, d.c, d.rd, d.cause, d.sysop };

  // ID：译码、读寄存器堆、查控制存储器、生成立即数，并检查这条指令是否引发异常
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
  uint32_t csr = BITS(inst, 31, 20), f3 = BITS(inst, 14, 12), cause = 0;
  int sysop = SYS_NONE;
  if (!c.valid) cause = 2;                        // 非法指令
  else if (c.sys) {
    if (inst == 0x00000073) cause = 11;           // ecall
    else if (inst == 0x30200073) sysop = SYS_MRET;
    else if (BITS(inst, 14, 12) == 1 && csr_ptr(csr)) sysop = SYS_CSRRW;
    else cause = 2;
  }
  if (!f.live) cause = 0;                         // 气泡不会引发异常
  if (cause) c = (Ctrl){0};                       // 引发异常的指令不再有任何控制信号

  // 冒险检测：EX 级是 lw，而本条指令要读它的目标寄存器，就停顿一个周期；
  // csrrw 要等前面的指令全部离开流水线才能进入 EX 级
  int use1 = !c.asel || c.branch;                 // 这条指令是否真的读 rs1
  int use2 = !c.bsel || c.memrw || c.branch;      // 是否真的读 rs2
  int stall = d.c.wbsel == WB_MEM && ((use1 && writes(d.c, d.rd, rs1)) ||
                                      (use2 && writes(d.c, d.rd, rs2)));
  if (sysop == SYS_CSRRW && (d.live || e.live || m.live)) stall = 1;

  // 预测：每条指令只在真正离开译码级的那个周期预测一次，停顿或被冲刷时不预测。
  // 条件分支问预测器，jal 的目标已经在手，返回指令问 RAS，其余的 jalr 沿用取指级的方向。
  uint32_t guess = f.steer ? f.stgt : f.pc + 4, pnext = guess;   // guess 是取指级已经在取的方向
  int go = f.live && !cause && !stall && !miss && !wbflush;
  if (go && c.branch) pnext = bp->predict(f.pc, f.pc + imm) ? f.pc + imm : f.pc + 4;
  if (go && c.jump && c.asel) pnext = f.pc + imm;
  int is_call = c.jump && rd == 1;                // 把返回地址存进 x1 的 jal 和 jalr 是调用
  int is_ret = c.jump && !c.asel && rd == 0 && rs1 == 1;   // jalr x0, 0(x1) 是返回
  if (go && is_ret) pnext = ras_pop();            // 返回的目标取自 RAS，而不是上次的目标
  if (go && is_call) ras_push(f.pc + 4);
  int redirect = pnext != guess;                  // 译码级纠正了取指级的方向

  if (stall || miss) idex = (IDEX){0};            // 停顿或冲刷时，向 EX 级送一个气泡
  else idex = (IDEX){ f.live, f.pc, x[rs1], x[rs2], imm, c, sub, rd, rs1, rs2,
                      cause, sysop, csr, f3, pnext };

  // IF：查 BTB，命中就直接从记录的目标取指；没有命中就顺序取指。
  // 译码级纠正了方向时，刚取进来的那条指令作废，下个周期从预测的目标取指；
  // 执行级发现预测错了，就把已经取进来的两条指令冲刷掉，从真正的下一个地址重新取指。
  // 停顿时 IF/ID 和 PC 都保持不变，下个周期重新译码同一条指令。
  if (miss) { ifid = (IFID){0}; pc = next; }
  else if (redirect) { ifid = (IFID){0}; pc = pnext; }
  else if (!stall) {
    BTBEntry h = btb[pc / 4 % BTB_N];
    int hit = h.valid && h.tag == pc;
    ifid = (IFID){ 1, pc, imem[pc / 4], hit, h.target };
    pc = hit ? h.target : pc + 4;
  }

  // 写回级发现异常（或执行 mret）时，更年轻的指令全部作废，从新的 PC 重新取指
  if (wbflush) {
    ifid = (IFID){0}; idex = (IDEX){0}; exmem = (EXMEM){0}; memwb = (MEMWB){0};
    pc = wbtarget;
  }
}
