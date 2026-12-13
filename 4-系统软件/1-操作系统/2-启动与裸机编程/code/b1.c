/* 第 1 步：一个真正用到栈的 C 函数。kmain 连着调用两次 putstr，
   第一次调用之前必须把返回地址压到栈上，sp 指向的地方得是真正可写的内存。 */
#define UART 0x10000000UL

__attribute__((noinline))
static void putstr(const char *p) {
  while (*p) *(volatile unsigned char *)UART = (unsigned char)*p++;
}

void kmain(void) {
  putstr("hello");
  putstr(" from C\n");
}
