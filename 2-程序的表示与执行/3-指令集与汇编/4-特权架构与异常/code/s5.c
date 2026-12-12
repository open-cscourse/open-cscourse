// 第 5 步：加一个开关，让异常推迟到下一条指令之后才被接受，用来看清不精确的异常会
// 坏成什么样。给出 late 时就是这种机器，不给就仍然是第 4 步那台精确的机器。
#include <string.h>
#include "cpu.h"

#define MIE  (1u << 3)                           // mstatus 的全局中断使能位
#define MPIE (1u << 7)                           // mstatus 里保存的陷入之前的中断使能位

#define MTIE (1u << 7)                           // mie 里的机器模式计时器中断使能位
#define MTIP (1u << 7)                           // mip 里的机器模式计时器中断挂起位
#define INTR (1u << 31)                          // mcause 的最高位，1 表示这次陷入是中断
#define MTIME    0x200                           // 计时器的读数，按字节地址映射在存储器里
#define MTIMECMP 0x208                           // 比较值，mtime 不小于它时计时器中断挂起

enum { ILLEGAL = 2, BREAKPOINT = 3, ECALL = 11, TIMER = 7 };   // 写进 mcause 的几个原因

uint32_t mstatus, mtvec, mepc, mcause, mhartid, mie, mip;   // 本模拟器实现的控制状态寄存器

static uint32_t *csr_addr(uint32_t a) {          // 把 12 位的 CSR 地址译成一个寄存器
  switch (a) {
    case 0x300: return &mstatus;                 // 机器模式的状态，其中有中断使能位
    case 0x304: return &mie;                     // 各个中断源各自的使能位
    case 0x305: return &mtvec;                   // 陷入处理程序的入口地址
    case 0x344: return &mip;                     // 各个中断源各自的挂起位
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

static uint32_t late_cause, late_epc;            // 已经发现、还没有被接受的异常
static int defer;                                // 还要再放过几条指令才接受它

static void trap(uint32_t cause, uint32_t epc) { // 硬件接受一次陷入时做的全部事情
  if (mtvec == 0) { stop = 1; why = "no-handler"; return; }   // 没装处理程序，机器只能停下
  mepc = epc;                                    // 记下出事的那条指令的地址
  mcause = cause;                                // 记下出事的原因
  mstatus = (mstatus & ~MPIE) | ((mstatus & MIE) << 4);   // 把当前的中断使能位存进 MPIE
  mstatus &= ~MIE;                               // 关中断，处理程序的开头不会再被打断
  pc = mtvec;                                    // 跳到处理程序的入口
}

static void mret(void) {                         // mret 把陷入时保存的状态恢复回去
  mstatus = (mstatus & ~MIE) | ((mstatus & MPIE) >> 4);   // MPIE 送回 MIE
  mstatus |= MPIE;                               // 规范要求 MPIE 随后置回 1
  pc = mepc;                                     // 回到 mepc 指出的那条指令
}

void step(void) {
  MEM(MTIME)++;                                              // 计时器每执行一条指令走一格
  if (MEM(MTIME) >= MEM(MTIMECMP)) mip |= MTIP;              // 到点了就把挂起位置起来
  else mip &= ~MTIP;                                         // 比较值被推后，挂起位随之清掉
  if ((mstatus & MIE) && (mie & mip & MTIP)) {               // 三个条件同时满足才接受中断
    trap(INTR | TIMER, pc);                                  // mepc 指向还没执行的那条指令
    return;
  }
  if (defer && --defer == 0) {                               // 迟到的异常到这时才被接受
    trap(late_cause, late_epc);
    return;
  }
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
    case 0x0f: break;             // fence 在这台按序执行的单核机器上不必做任何事
    case 0x73:
      if (inst == 0x00000073) trap(ECALL, here);             // ecall 请求上层环境提供服务
      else if (inst == 0x00100073) trap(BREAKPOINT, here);   // ebreak 把控制交给调试器
      else if (inst == 0x30200073) mret();                   // mret 从陷入返回
      else if (!csr_access(inst)) trap(ILLEGAL, here);       // 非法的 CSR 访问
      break;
    default:
      if (strcmp(mode, "late") != 0) trap(ILLEGAL, here);    // 精确的机器当场接受这个异常
      else { late_cause = ILLEGAL; late_epc = here; defer = 2; }   // 推迟到下一条指令之后
  }
}

void dump(void) {
  printf(" mstatus=0x%x mtvec=%u mepc=%u mcause=0x%x mie=0x%x mip=0x%x",
         mstatus, mtvec, mepc, mcause, mie, mip);
}
