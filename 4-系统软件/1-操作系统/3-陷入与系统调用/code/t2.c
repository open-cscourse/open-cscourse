/* 第 2 步：把应用放到低特权级上去跑。内核用 mret 把特权级降到用户模式，
   同时把物理内存保护的窗口只开在用户那一段上。于是第 0 步里随手做成的几件事，
   现在每一件都会陷入，而内核拿得到原因与出错地址。 */
#include "trap.h"

struct ktable { u64 calls, uid, allowed; };
struct ktable ktab = { 3, 1000, 0 };

static struct trapframe utf;         /* 这个用户程序的现场 */
static int stage;                    /* 轮到第几个试探 */

/* 四个用户程序，都放在 .user.text 里，也就是保护窗口之内。 */
#define USER __attribute__((section(".user.text"), noreturn)) static void

USER u_poke(u64 addr) {              /* 改内核的数据：地址内核给的，确实是对的 */
  *(volatile u64 *)addr = 0;
  for (;;);
}
USER u_priv(void) {                  /* 读一个特权寄存器 */
  u64 v;
  __asm__ volatile ("csrr %0, mstatus" : "=r"(v));
  (void)v;
  for (;;);
}
USER u_device(void) {                /* 直接写串口的发送寄存器 */
  *(volatile unsigned char *)UART_BASE = '!';
  for (;;);
}
USER u_counter(void) {               /* 读周期计数器，内核没开这个权限 */
  u64 v;
  __asm__ volatile ("rdcycle %0" : "=r"(v));
  (void)v;
  for (;;);
}

static const char *what[] = { "改内核数据", "读特权寄存器", "写设备寄存器", "读周期计数器" };

/* 用户态陷进来就走到这里。这一步还没有合法的请求，凡陷入一律当作越界，
   报一笔之后换下一个试探，所以它从不返回到出事的那条指令上去。 */
struct trapframe *usertrap(struct trapframe *tf) {
  u64 cause = CSRR(mcause);
  print("  %s：陷入 %lu（%s）出事指令 %p 出错地址 %p\n",
        what[stage], cause, cause_name(cause), tf->epc, CSRR(mtval));
  stage++;
  if (stage == 1) run_user(tf, (u64)u_priv, 0);
  if (stage == 2) run_user(tf, (u64)u_device, 0);
  if (stage == 3) run_user(tf, (u64)u_counter, 0);
  print("内核数据原封不动：uid %lu 权限 %lx 服务 %lu 次\n", ktab.uid, ktab.allowed, ktab.calls);
  print("四次试探全被硬件挡了回来，一次也没有得手。\n");
  halt(0);
  return tf;
}

int kmain(void) {
  pmp_user((u64)_user_start, (u64)_user_end);
  print("用户区间 %p .. %p，内核的 ktab 在 %p\n",
        (u64)_user_start, (u64)_user_end, (u64)&ktab);
  print("下去之前 mstatus = %p\n", CSRR(mstatus));
  run_user(&utf, (u64)u_poke, (u64)&ktab);
  return 0;
}
