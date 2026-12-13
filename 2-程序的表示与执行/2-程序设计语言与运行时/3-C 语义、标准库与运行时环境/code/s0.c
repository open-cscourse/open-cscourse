/* 第 0 步：不链接标准库的最小程序。自己定义入口，用两次系统调用写一行字并退出。
   cc -std=c11 -nostdlib -ffreestanding -static -O2 -o s0 s0.c */

/* 入口是被跳进来的而不是被调用的，栈上没有返回地址，所以要自己把栈对齐到 16 字节，
   否则后面任何一个用对齐访存指令的函数都会崩掉。真实的 crt1.o 开头做的就是这件事。 */
__asm__(".globl _start\n"
        "_start:\n"
        "  xorl %ebp, %ebp\n"            /* 清零帧指针，标记最外层栈帧 */
        "  andq $-16, %rsp\n"            /* 对齐，call 再压入 8 字节正好符合调用约定 */
        "  call start_c\n");

static long sys3(long n, long a, long b, long c) {   /* x86-64 Linux 的系统调用约定 */
  long r;
  __asm__ volatile("syscall" : "=a"(r) : "a"(n), "D"(a), "S"(b), "d"(c)
                             : "rcx", "r11", "memory");
  return r;
}

static const char msg[] = "这一行没有经过标准库\n";

void start_c(void);
void start_c(void) {
  sys3(1, 1, (long)msg, sizeof msg - 1);   /* write(1, msg, len) */
  sys3(60, 0, 0, 0);                       /* exit(0)，程序自己停不下来 */
  __builtin_unreachable();
}
