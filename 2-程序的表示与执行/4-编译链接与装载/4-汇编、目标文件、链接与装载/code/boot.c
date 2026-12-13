/* 程序的入口与输出。入口是被跳进来的而不是被调用的，写法与“C 语义、标准库与运行时
   环境”小节的裸程序相同；这里不链接任何库，printf 之类一概没有。 */
extern void run(void);
extern int result;

static long sys(long n, long a, long b, long c) {
  long r;
  __asm__ volatile("syscall" : "=a"(r) : "a"(n), "D"(a), "S"(b), "d"(c)
                             : "rcx", "r11", "memory");
  return r;
}

void start_c(void) {
  char buf[3];
  run();
  buf[0] = (char)('0' + result / 10);
  buf[1] = (char)('0' + result % 10);
  buf[2] = '\n';
  sys(1, 1, (long)buf, 3);       /* write(1, buf, 3) */
  sys(60, 0, 0, 0);              /* exit(0)，程序自己停不下来 */
  __builtin_unreachable();
}

__asm__(".globl _start\n"
        "_start:\n"
        "  xorl %ebp, %ebp\n"
        "  andq $-16, %rsp\n"
        "  call start_c\n");
