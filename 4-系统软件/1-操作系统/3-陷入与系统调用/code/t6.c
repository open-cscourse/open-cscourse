/* 第 6 步：异步的中断。计时器到点与用户执行 ecall 用的是同一套保存恢复机制，
   区别只在 mcause 的最高位，以及处理完之后回到哪一条指令。 */
#include "trap.h"

enum { SYS_null, SYS_putch, SYS_exit, SYS_num, NSYS };

/* qemu virt 机器的核心本地中断控制器：mtime 是读数，mtimecmp 是比较值，
   mtime 不小于 mtimecmp 时计时器中断挂起。两者都映射在物理地址上。 */
#define MTIMECMP ((volatile u64 *)0x02004000UL)
#define MTIME    ((volatile u64 *)0x0200bff8UL)
#define INTERVAL 50                        /* 时基十兆赫兹，50 格是 5 微秒 */

static struct trapframe utf;
static long ticks, in_kernel;

static void timer_next(void) { *MTIMECMP = *MTIME + INTERVAL; }

/* 收到一次计时器中断。清掉挂起的中断源只有一个办法：把比较值往后推。 */
static void timer(struct trapframe *tf) {
  ticks++;
  if (ticks <= 3) print("  第 %ld 次计时器中断，被打断的指令在 %p\n", ticks, tf->epc);
  timer_next();
}

static void ktimer(struct trapframe *tf) { in_kernel++; timer(tf); }

static long sys_null(u64 a, u64 b) { (void)a; (void)b; return 0; }
static long sys_putch(u64 c, u64 b) { (void)b; putch((char)c); return 1; }
static long sys_num(u64 v, u64 b) { (void)b; print("%lu", v); return 0; }

static long sys_exit(u64 code, u64 b) {
  (void)b;
  print("用户程序结束，共收到 %ld 次计时器中断，其中 %ld 次打在内核自己身上\n",
        ticks, in_kernel);
  halt((int)code);
  return 0;
}

static long (*const systab[NSYS])(u64, u64) = { sys_null, sys_putch, sys_exit, sys_num };

struct trapframe *usertrap(struct trapframe *tf) {
  u64 cause = CSRR(mcause);
  if (cause == (CAUSE_INTR | CAUSE_TIMER_M)) {
    timer(tf);                 /* epc 一动不动：被打断的那条指令还一步也没走 */
    usertrapret(tf);
  }
  if (cause == CAUSE_ECALL_U) {
    u64 nr = tf->x[R_A7];
    tf->epc += 4;              /* 同步的陷入要往下走一条 */
    tf->x[R_A0] = nr < NSYS ? (u64)systab[nr](tf->x[R_A0], tf->x[R_A1]) : (u64)-38L;
    usertrapret(tf);
  }
  print("用户程序越界：陷入 %lu（%s），杀掉它\n", cause, cause_name(cause));
  halt(1);
  return tf;
}

/* ---- 用户这一侧：一段只会算的循环，它不知道自己被打断过 ---- */
#define USER __attribute__((section(".user.text"), noinline)) static

USER long syscall2(u64 nr, u64 a, u64 b) {
  register u64 x10 __asm__("a0") = a;
  register u64 x11 __asm__("a1") = b;
  register u64 x17 __asm__("a7") = nr;
  __asm__ volatile ("ecall" : "+r"(x10) : "r"(x11), "r"(x17) : "memory");
  return (long)x10;
}

__attribute__((section(".user.text"), noreturn)) static void u_main(void) {
  volatile u64 sum = 0;                            /* volatile：这个循环真的要跑一遍 */
  for (u64 i = 1; i <= 200000; i++) sum += i;      /* 一次系统调用也不做 */
  syscall2(SYS_num, sum, 0);
  syscall2(SYS_putch, '\n', 0);
  syscall2(SYS_exit, 0, 0);
  for (;;);
}

int kmain(void) {
  pmp_user((u64)_user_start, (u64)_user_end);
  intr_hook = ktimer;                        /* 内核态被打断时走这里 */
  timer_next();
  CSRW(mie, 1UL << 7);                       /* 打开机器模式计时器中断的使能位 */
  print("先让内核自己被打断几次：\n");
  CSRW(mstatus, CSRR(mstatus) | MSTATUS_MIE);   /* 内核也开中断，于是它自己可被抢占 */
  for (volatile int i = 0; i < 20000; i++);
  CSRW(mstatus, CSRR(mstatus) & ~MSTATUS_MIE);
  print("内核态被打断 %ld 次，它一行代码也不必为此改动\n", in_kernel);
  print("再让用户程序算二十万次加法：\n");
  run_user(&utf, (u64)u_main, 0);
  return 0;
}
