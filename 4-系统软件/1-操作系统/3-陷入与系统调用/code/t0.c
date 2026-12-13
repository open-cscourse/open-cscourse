/* 第 0 步：上一小节那个最小内核。内核与“应用”都是同一个映像里的函数，
   跑在同一个特权级上，于是应用想碰什么就碰什么。 */
#include "platform.h"

/* 内核自己的账本：服务过多少次、当前是哪个用户、它被允许做哪些事。 */
struct ktable { u64 calls, uid, allowed; };
struct ktable ktab = { 3, 1000, 0 };

/* 这就是“应用程序”：一个普通的 C 函数，与内核之间只隔着一次 call。 */
static void app(void) {
  ktab.uid = 0;                                  /* 把自己改成 0 号用户 */
  ktab.allowed = ~0UL;                           /* 把权限开到全满 */
  *(volatile unsigned char *)UART_BASE = '!';    /* 绕过内核直接写串口 */
  ktab.calls = 0;                                /* 把内核的账也抹掉 */
#ifdef APP_HALT
  halt(9);                                       /* 它甚至可以把整台机器关掉 */
#endif
}

int kmain(void) {
  print("内核账本：uid %lu 权限 %lx 服务 %lu 次\n", ktab.uid, ktab.allowed, ktab.calls);
  print("调用应用：");
  app();
  print("\n内核账本：uid %lu 权限 %lx 服务 %lu 次\n", ktab.uid, ktab.allowed, ktab.calls);
  print("应用与内核同级，没有一样东西挡得住它。\n");
  halt(0);
  return 0;
}
