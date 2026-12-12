// 第 1 步：加入控制状态寄存器与 csrrw、csrrs、csrrc 三条指令。
// 程序可以读写 mstatus、mtvec、mepc、mcause，但硬件还不会自己用它们。
#include "cpu.h"

uint32_t mstatus, mtvec, mepc, mcause, mhartid;  // 本模拟器实现的控制状态寄存器

static uint32_t *csr_addr(uint32_t a) {          // 把 12 位的 CSR 地址译成一个寄存器
  switch (a) {
    case 0x300: return &mstatus;                 // 机器模式的状态，其中有中断使能位
    case 0x305: return &mtvec;                   // 陷入处理程序的入口地址
    case 0x341: return &mepc;                    // 陷入时的程序计数器
    case 0x342: return &mcause;                  // 陷入的原因
    case 0xf14: return &mhartid;                 // 本硬件线程的编号，地址表明它只读
    default: return 0;                           // 这台机器没有实现的地址
  }
}

static int csr_access(uint32_t inst) {           // 返回 0 表示这条指令非法
  uint32_t a = BITS(inst, 31, 20), f3 = BITS(inst, 14, 12);
  uint32_t rd = BITS(inst, 11, 7), rs1 = BITS(inst, 19, 15), *p = csr_addr(a);
  int write = (f3 == 1 || rs1 != 0);             // csrrs、csrrc 的 rs1 为 x0 时只读不写
  if (f3 < 1 || f3 > 3) return 0;                // 本模拟器只实现 csrrw、csrrs、csrrc
  if (!p || (write && BITS(a, 11, 10) == 3)) return 0;  // 地址没实现，或者要写只读的 CSR
  uint32_t old = *p, v = x[rs1];
  if (f3 == 1) *p = v;                           // csrrw 把整个寄存器换掉
  else if (write) *p = f3 == 2 ? old | v : old & ~v;    // csrrs 置位，csrrc 清零
  if (rd) x[rd] = old;                           // 旧值一律先读出来，所以读改写只用一条指令
  return 1;
}

void step(void) {
  uint32_t inst = MEM(pc);                                   // 取指
  uint32_t op = BITS(inst, 6, 0), f3 = BITS(inst, 14, 12);   // 译码
  uint32_t rd = BITS(inst, 11, 7), rs1 = BITS(inst, 19, 15), rs2 = BITS(inst, 24, 20);
  uint32_t a = x[rs1], b = x[rs2];
  int32_t immI = SEXT(BITS(inst, 31, 20), 12);
  int32_t immS = SEXT(BITS(inst, 31, 25) << 5 | rd, 12);
  int32_t immB = SEXT(BITS(inst, 31, 31) << 12 | BITS(inst, 7, 7) << 11 |
                      BITS(inst, 30, 25) << 5 | BITS(inst, 11, 8) << 1, 13);
  int32_t immJ = SEXT(BITS(inst, 31, 31) << 20 | BITS(inst, 19, 12) << 12 |
                      BITS(inst, 20, 20) << 11 | BITS(inst, 30, 21) << 1, 21);
  uint32_t here = pc;                                        // 这条指令自己的地址
  pc = here + 4;                                             // 先按顺序更新，跳转指令再改写
  switch (op) {                                              // 执行
    case 0x33: if (rd) x[rd] = BITS(inst, 30, 30) ? a - b : a + b; break;  // add, sub
    case 0x13: if (rd) x[rd] = a + immI; break;                            // addi
    case 0x03: if (rd) x[rd] = MEM(a + immI); break;                       // lw
    case 0x23: MEM(a + immS) = b; break;                                   // sw
    case 0x63: if (f3 ? a != b : a == b) pc = here + immB; break;          // beq, bne
    case 0x6f: if (rd) x[rd] = here + 4; pc = here + immJ; break;          // jal
    case 0x73: if (!csr_access(inst)) { stop = 1; why = "illegal"; } break;  // 访问 CSR
    default: stop = 1; why = "illegal";          // 不认识的指令，解释器只能就地停下来
  }
}

void dump(void) {
  printf(" mstatus=0x%x mtvec=%u mepc=%u mcause=0x%x", mstatus, mtvec, mepc, mcause);
}
