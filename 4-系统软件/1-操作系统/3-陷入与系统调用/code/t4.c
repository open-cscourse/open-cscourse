/* 第 4 步：参数里带着一个用户态的指针。内核照着它读写意味着什么，以及边界检查与
   错误码该怎么做。编译时给出 -DSTRICT=1 就是检查过的那一版。 */
#include "trap.h"

#ifndef STRICT
#define STRICT 0
#endif

enum { SYS_null, SYS_putch, SYS_exit, SYS_num, SYS_write, NSYS };

static struct trapframe utf;

/* 内核里的一点私货，用户程序不该读到它。 */
static const char ksecret[] = "内核自己的数据";

/* 把用户的 len 个字节抄进内核的缓冲区。三件事要查：长度不超过缓冲区、
   整个区间落在这个用户的那一段里、加法本身不溢出。 */
static int copyin(char *dst, u64 src, u64 len) {
  if (len > 64) return -1;
  if (src + len < src) return -1;
  if (src < (u64)_user_start || src + len > (u64)_user_end) return -1;
  for (u64 i = 0; i < len; i++) dst[i] = *(volatile char *)(src + i);
  return 0;
}

static long sys_write(u64 buf, u64 len) {
  if (!STRICT) {                              /* 照着用户给的指针读，内核的权限读 */
    for (u64 i = 0; i < len; i++) putch(*(volatile char *)(buf + i));
    return (long)len;
  }
  char tmp[64];
  if (copyin(tmp, buf, len) < 0) return -14;  /* Linux 的 EFAULT 就是 14 号 */
  for (u64 i = 0; i < len; i++) putch(tmp[i]);
  return (long)len;
}

static long sys_null(u64 a, u64 b) { (void)a; (void)b; return 0; }
static long sys_putch(u64 c, u64 b) { (void)b; putch((char)c); return 1; }
static long sys_num(u64 v, u64 b) { (void)b; print("%ld", (long)v); return 0; }

static long sys_exit(u64 code, u64 b) {
  (void)b;
  print("用户程序结束，退出码 %lu\n", code);
  halt((int)code);
  return 0;
}

static long (*const systab[NSYS])(u64, u64) = {
  sys_null, sys_putch, sys_exit, sys_num, sys_write
};

struct trapframe *usertrap(struct trapframe *tf) {
  u64 cause = CSRR(mcause);
  if (cause == CAUSE_ECALL_U) {
    u64 nr = tf->x[R_A7];
    tf->epc += 4;
    tf->x[R_A0] = nr < NSYS ? (u64)systab[nr](tf->x[R_A0], tf->x[R_A1]) : (u64)-38L;
    usertrapret(tf);
  }
  print("用户程序越界：陷入 %lu（%s）出错地址 %p，杀掉它\n",
        cause, cause_name(cause), CSRR(mtval));
  halt(1);
  return tf;
}

/* ---- 用户这一侧 ---- */
#define USER __attribute__((section(".user.text"), noinline)) static

USER long syscall2(u64 nr, u64 a, u64 b) {
  register u64 x10 __asm__("a0") = a;
  register u64 x11 __asm__("a1") = b;
  register u64 x17 __asm__("a7") = nr;
  __asm__ volatile ("ecall" : "+r"(x10) : "r"(x11), "r"(x17) : "memory");
  return (long)x10;
}

static volatile long u_errno __attribute__((section(".user.data")));

/* 库函数的样子：成功返回字节数，失败返回 -1，把错误码留在 errno 里。 */
USER long uwrite(const char *buf, u64 len) {
  long r = syscall2(SYS_write, (u64)buf, len);
  if (r < 0) { u_errno = -r; return -1; }
  return r;
}

static const char own[] __attribute__((section(".user.rodata"))) = "用户自己的缓冲区\n";
static const char tag[] __attribute__((section(".user.rodata"))) = "  返回 ";

__attribute__((section(".user.text"), noreturn)) static void u_main(u64 secret) {
  uwrite(own, sizeof own - 1);                /* 自己的缓冲区，一切正常 */

  long r = uwrite((const char *)secret, 21);  /* 把内核的地址当作自己的缓冲区交过去 */
  for (const char *p = tag; *p; p++) syscall2(SYS_putch, (u64)*p, 0);
  syscall2(SYS_num, (u64)r, 0);
  syscall2(SYS_putch, ' ', 0);
  syscall2(SYS_num, (u64)u_errno, 0);
  syscall2(SYS_putch, '\n', 0);

  r = uwrite((const char *)0x90000000UL, 8);  /* 一个谁也没有的地址 */
  for (const char *p = tag; *p; p++) syscall2(SYS_putch, (u64)*p, 0);
  syscall2(SYS_num, (u64)r, 0);
  syscall2(SYS_putch, ' ', 0);
  syscall2(SYS_num, (u64)u_errno, 0);
  syscall2(SYS_putch, '\n', 0);

  syscall2(SYS_exit, 0, 0);
  for (;;);
}

int kmain(void) {
  pmp_user((u64)_user_start, (u64)_user_end);
  print("检查用户指针：%s\n", STRICT ? "是" : "否");
  print("内核的那段字符串在 %p\n", (u64)ksecret);
  run_user(&utf, (u64)u_main, (u64)ksecret);
  return 0;
}
