// 参考机器：3.2.1 的单周期处理器（带异常的版本），加上乘法指令。
// 其余各个文件里的乱序核，最终都必须得到与它相同的寄存器和内存。
#include "machine.h"

enum { IMM_I, IMM_S, IMM_B, IMM_J };       // ImmSel
enum { WB_ALU, WB_MEM, WB_PC4 };           // WBSel
enum { ALU_ADD, ALU_FUNCT };               // ALUSel 选择固定做加法，或由 funct7 决定加减

typedef struct {                           // 一条微指令就是一组控制信号
  unsigned valid : 1, sys : 1,             // 新增两列，标记合法指令和 SYSTEM 类指令
           immsel : 2, asel : 1, bsel : 1, alusel : 1,
           memrw : 1, regwen : 1, wbsel : 2, branch : 1, jump : 1;
} Ctrl;

static const Ctrl rom[128] = {             // 控制存储器，以 7 位操作码为地址
  //        valid、sys、immsel、asel、bsel、alusel、memrw、regwen、wbsel、branch、jump
  [0x33] = { 1, 0, IMM_I, 0, 0, ALU_FUNCT, 0, 1, WB_ALU, 0, 0 },  // add, sub
  [0x13] = { 1, 0, IMM_I, 0, 1, ALU_ADD,   0, 1, WB_ALU, 0, 0 },  // addi
  [0x03] = { 1, 0, IMM_I, 0, 1, ALU_ADD,   0, 1, WB_MEM, 0, 0 },  // lw
  [0x23] = { 1, 0, IMM_S, 0, 1, ALU_ADD,   1, 0, WB_ALU, 0, 0 },  // sw
  [0x63] = { 1, 0, IMM_B, 1, 1, ALU_ADD,   0, 0, WB_ALU, 1, 0 },  // beq
  [0x6f] = { 1, 0, IMM_J, 1, 1, ALU_ADD,   0, 1, WB_PC4, 0, 1 },  // jal
  [0x73] = { 1, 1, IMM_I, 0, 0, ALU_ADD,   0, 0, WB_ALU, 0, 0 },  // ecall, mret, csrrw
};

uint32_t mepc, mcause, mtvec;              // 控制状态寄存器（CSR）
uint32_t reg(int r) { return x[r]; }
int halted(void) { return pc >= prog_end; }
void show_trace(void) {}

static void trap(uint32_t cause) {         // 进入异常时记下现场，跳到处理程序
  mepc = pc;
  mcause = cause;
  pc = mtvec;
}

void step(void) {
  cycle++;                                 // 参考机器每个周期执行一条指令
  uint32_t inst = imem[pc / 4];
  Ctrl c = rom[BITS(inst, 6, 0)];          // 查控制存储器
  if (!c.valid) { trap(2); return; }       // 非法指令不改变任何其他状态
  if (c.sys) {                             // SYSTEM 类指令再按其余字段细分
    uint32_t csr = BITS(inst, 31, 20);
    uint32_t rd = BITS(inst, 11, 7);
    uint32_t rs1 = BITS(inst, 19, 15);
    uint32_t *r = csr == 0x305 ? &mtvec : csr == 0x341 ? &mepc
                : csr == 0x342 ? &mcause : 0;  // csrrw 要读写的 CSR
    if (inst == 0x00000073) trap(11);                  // ecall
    else if (inst == 0x30200073) { pc = mepc; retired++; }   // mret 返回 mepc
    else if (BITS(inst, 14, 12) == 1 && r) {           // csrrw 交换 CSR 与寄存器
      uint32_t old = *r;
      *r = x[rs1];
      if (rd != 0) x[rd] = old;
      pc = pc + 4;
      retired++;
    } else trap(2);
    return;
  }

  // 以下全是数据通路，只按 c 里的控制信号做选择
  uint32_t rd  = BITS(inst, 11, 7);
  uint32_t rs1 = BITS(inst, 19, 15);
  uint32_t rs2 = BITS(inst, 24, 20);
  uint32_t imm =
    c.immsel == IMM_I ? SEXT(BITS(inst, 31, 20), 12) :
    c.immsel == IMM_S ? SEXT(BITS(inst, 31, 25) << 5 | BITS(inst, 11, 7), 12) :
    c.immsel == IMM_B ? SEXT(BITS(inst, 31, 31) << 12 | BITS(inst, 7, 7) << 11 |
                             BITS(inst, 30, 25) << 5  | BITS(inst, 11, 8) << 1, 13) :
                        SEXT(BITS(inst, 31, 31) << 20 | BITS(inst, 19, 12) << 12 |
                             BITS(inst, 20, 20) << 11 | BITS(inst, 30, 21) << 1, 21);
  int breq = (x[rs1] == x[rs2]);
  uint32_t a = c.asel ? pc : x[rs1];
  uint32_t b = c.bsel ? imm : x[rs2];
  int sub = (c.alusel == ALU_FUNCT && BITS(inst, 30, 30));   // sub 的 funct7 是 0x20
  uint32_t alu = sub ? a - b : a + b;
  if (BITS(inst, 6, 0) == 0x33 && BITS(inst, 25, 25)) alu = a * b;   // 与单周期处理器相比，唯一新增的是乘法
  uint32_t rdata = DMEM(alu);
  if (c.memrw) DMEM(alu) = x[rs2];
  uint32_t wb = c.wbsel == WB_ALU ? alu : c.wbsel == WB_MEM ? rdata : pc + 4;
  if (c.regwen && rd != 0) x[rd] = wb;
  pc = (c.jump || (c.branch && breq)) ? alu : pc + 4;
  retired++;
}
