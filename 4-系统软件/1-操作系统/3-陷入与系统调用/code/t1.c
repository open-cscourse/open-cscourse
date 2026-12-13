/* 第 1 步：装上陷入入口。出了事硬件不再把机器扔在原地，而是把控制交给 kernelvec，
   处理程序报出原因、出错地址与出事指令的地址，再决定回到哪里接着跑。 */
#include "trap.h"

static int handled;
static volatile u64 sink;                             /* 防止编译器把循环整个优化掉 */
static volatile u64 *nowhere = (u64 *)0x90000000UL;   /* 主存末端之外，没有内存也没有设备 */

/* 软件做出那条机器没有的指令该有的效果：数清一个寄存器里有几位是 1。
   不许内联，于是全程序只有这一份，两种做法算的是同一段代码。 */
static __attribute__((noinline)) u64 popcount(u64 v) {
  u64 n = 0;
  while (v) { n += v & 1; v >>= 1; }
  return n;
}

/* 内核自己出事时走到这里。现场已经存好，可以放心用任何一个寄存器。
   返回值仍是现场的地址：a0 是调用者保存的寄存器，入口要靠这个返回值找回基址。 */
struct trapframe *kerneltrap(struct trapframe *tf) {
  u64 cause = CSRR(mcause), tval = CSRR(mtval);
  u32 inst = *(volatile u32 *)tf->epc;
  handled++;
  if (cause == CAUSE_ILLEGAL && (inst & 0x7f) == 0x0b) {   /* custom-0 那一族编码 */
    int rd = (inst >> 7) & 31, rs1 = (inst >> 15) & 31;    /* 自己把指令译一遍 */
    if (rd) tf->x[rd] = popcount(tf->x[rs1]);
    tf->epc += 4;                                          /* 回到它的下一条 */
    return tf;
  }
  print("  陷入 %lu（%s）出事指令 %p 指令编码 %x 出错地址 %p\n",
        cause, cause_name(cause), tf->epc, inst, tval);
  tf->epc += inst_len(tf->epc);        /* 跳过出事的那条指令，程序接着往下跑 */
  return tf;
}

/* 一条本机没有实现的指令：custom-0 的操作码，funct3 与 funct7 都取零。
   约定它把 rs1 里置 1 的位数放进 rd，机器一定不认得它，只能由内核做出来。 */
static u64 pcnt(u64 v) {
  u64 r;
  __asm__ volatile (".insn r 0x0b, 0, 0, %0, %1, zero" : "=r"(r) : "r"(v));
  return r;
}

int kmain(void) {
  print("内核跑起来了，mtvec = %p\n", CSRR(mtvec));
  print("执行一条非法指令：\n");
  __asm__ volatile (".word 0xffffffff");
  print("读主存末端之外的一个地址：\n");
  u64 v = *nowhere;
  print("那条取数指令被跳过了，目的寄存器没有人写，程序读到的是 %lu，内核还活着。\n", v);

  u64 x = 0x0123456789abcdefUL;
  print("模拟那条机器没有的指令：pcnt(%lx) = %lu，软件算出来是 %lu\n",
        x, pcnt(x), popcount(x));
  u64 t0 = rdcycle();
  for (int i = 0; i < 1000; i++) sink = pcnt(x + i);        /* 每一次都要陷入一趟 */
  u64 t1 = rdcycle();
  for (int i = 0; i < 1000; i++) sink = popcount(x + i);    /* 同样的事，直接在本地算 */
  u64 t2 = rdcycle();
  print("一千次：靠陷入模拟 %lu 周期，直接在本地算 %lu 周期，差 %lu 周期每次\n",
        t1 - t0, t2 - t1, (t1 - t0 - (t2 - t1)) / 1000);
  print("共接住 %d 次陷入。\n", handled);
  halt(0);
  return 0;
}
