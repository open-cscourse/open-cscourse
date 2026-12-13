/* 第 3 步：在挡住一切的墙上开一扇门。用户态执行一条 ecall，硬件按约定陷入内核，
   内核从现场里取出调用号与参数，查表执行，把结果写回 a0，再返回到 ecall 的下一条。 */
#include "trap.h"

enum { SYS_null, SYS_putch, SYS_exit, SYS_num, NSYS };   /* 这台机器的四个系统调用 */

static struct trapframe utf;
static long calls;

/* ---- 内核这一侧：四个服务例程与一张分发表 ---- */

static long sys_null(u64 a, u64 b) { (void)a; (void)b; return 0; }

static long sys_putch(u64 c, u64 b) { (void)b; putch((char)c); return 1; }

static long sys_num(u64 v, u64 b) { (void)b; print("%lu", v); return 0; }

static long sys_exit(u64 code, u64 b) {
  (void)b;
  print("用户程序结束，退出码 %lu，一共服务了 %ld 次\n", code, calls);
  halt((int)code);
  return 0;
}

static long (*const systab[NSYS])(u64, u64) = { sys_null, sys_putch, sys_exit, sys_num };

/* 用户态陷进来：是 ecall 就当作一次服务请求，别的仍然当作越界。 */
struct trapframe *usertrap(struct trapframe *tf) {
  u64 cause = CSRR(mcause);
  if (cause == CAUSE_ECALL_U) {
    u64 nr = tf->x[R_A7];                      /* 调用号在 a7 */
    calls++;
    tf->epc += 4;                              /* ecall 占四个字节，回到它的下一条 */
    tf->x[R_A0] = nr < NSYS ? (u64)systab[nr](tf->x[R_A0], tf->x[R_A1])
                            : (u64)-38L;       /* 没有这个号，照 Linux 的 ENOSYS 返回 */
    usertrapret(tf);                           /* 不返回 */
  }
  print("用户程序越界：陷入 %lu（%s）出事指令 %p 出错地址 %p，杀掉它\n",
        cause, cause_name(cause), tf->epc, CSRR(mtval));
  halt(1);
  return tf;
}

/* ---- 用户这一侧：一个最小的库 ---- */
#define USER __attribute__((section(".user.text"), noinline)) static

/* 系统调用的封装：号放 a7，参数放 a0 与 a1，返回值在 a0。
   与普通函数调用的区别只有一条指令，可是这条指令会换特权级。 */
USER long syscall2(u64 nr, u64 a, u64 b) {
  register u64 x10 __asm__("a0") = a;
  register u64 x11 __asm__("a1") = b;
  register u64 x17 __asm__("a7") = nr;
  __asm__ volatile ("ecall" : "+r"(x10) : "r"(x11), "r"(x17) : "memory");
  return (long)x10;
}

USER long nocall(u64 nr, u64 a, u64 b) {       /* 同样的壳子，里面不陷入 */
  (void)nr; (void)b;
  return (long)a;
}

static volatile long usink __attribute__((section(".user.data")));  /* 挡住编译器的优化 */

#define TEXT __attribute__((section(".user.rodata"))) static const char
TEXT hello[] = "你好，内核。这一行字是一个字符一次系统调用送出来的。\n";
TEXT l1[] = "一次系统调用往返 ", l2[] = " 拍，一次普通函数调用 ", l3[] = " 拍\n";
TEXT l4[] = "不存在的调用号返回 -", l5[] = "\n";

USER void uputs(const char *s) { for (; *s; s++) syscall2(SYS_putch, (u64)*s, 0); }

__attribute__((section(".user.text"), noreturn)) static void u_main(void) {
  uputs(hello);

  u64 t0 = rdcycle();
  for (int i = 0; i < 1000; i++) usink = syscall2(SYS_null, (u64)i, 0);
  u64 t1 = rdcycle();
  for (int i = 0; i < 1000; i++) usink = nocall(SYS_null, (u64)i, 0);
  u64 t2 = rdcycle();

  uputs(l1);
  syscall2(SYS_num, (t1 - t0) / 1000, 0);      /* 一次系统调用往返多少拍 */
  uputs(l2);
  syscall2(SYS_num, (t2 - t1) / 1000, 0);      /* 一次普通函数调用多少拍 */
  uputs(l3);
  long bad = syscall2(999, 0, 0);              /* 一个不存在的号 */
  uputs(l4);
  syscall2(SYS_num, (u64)-bad, 0);             /* 返回的是负的错误码 */
  uputs(l5);
  syscall2(SYS_exit, 0, 0);
  for (;;);
}

int kmain(void) {
  pmp_user((u64)_user_start, (u64)_user_end);
  CSRW(mcounteren, 1);                /* 把周期计数器的读权限放给用户态 */
  CSRW(scounteren, 1);                /* 这台机器实现了监管模式，它那一份也要放开 */
  print("用户入口 %p，用户栈顶 %p\n", (u64)u_main, (u64)_user_stack_top);
  run_user(&utf, (u64)u_main, 0);
  return 0;
}
