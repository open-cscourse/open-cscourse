/* 第 3 步在本机上的实验：终端是一个字符设备，它与别的字符设备的差别不在硬件上，
   而在设备与用户程序之间多夹了一层行规程。实验在一对伪终端上做，不碰真终端。 */
#define _GNU_SOURCE
#include <pty.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <termios.h>
#include <time.h>
#include <unistd.h>

static void die(const char *m) { perror(m); exit(1); }

/* 等一小会儿再读，让另一端写进去的字节先穿过行规程。 */
static ssize_t slurp(int fd, char *buf, size_t n) {
  struct timespec t = { 0, 50 * 1000 * 1000 };
  nanosleep(&t, 0);
  ssize_t r = read(fd, buf, n);
  return r < 0 ? 0 : r;
}

static void show(const char *what, const char *b, ssize_t n) {
  printf("  %s 共 %zd 字节：", what, n);
  for (ssize_t i = 0; i < n; i++) {
    unsigned char c = (unsigned char)b[i];
    if (c == '\r') printf("\\r");
    else if (c == '\n') printf("\\n");
    else if (c < 0x20 || c >= 0x7f) printf("\\x%02x", c);
    else putchar(c);
  }
  putchar('\n');
}

int main(void) {
  int m, s;
  if (openpty(&m, &s, 0, 0, 0)) die("开一对伪终端");

  struct termios t0;
  if (tcgetattr(s, &t0)) die("取终端属性");
  printf("伪终端的默认属性：ICANON=%d ECHO=%d ISIG=%d OPOST=%d ONLCR=%d\n",
         !!(t0.c_lflag & ICANON), !!(t0.c_lflag & ECHO), !!(t0.c_lflag & ISIG),
         !!(t0.c_oflag & OPOST), !!(t0.c_oflag & ONLCR));
  printf("擦除字符是 0x%02x，中断字符是 0x%02x，文件结尾字符是 0x%02x\n",
         t0.c_cc[VERASE], t0.c_cc[VINTR], t0.c_cc[VEOF]);

  /* 输出方向：程序写一个换行，行规程按 ONLCR 把它变成回车加换行。 */
  char buf[64];
  if (write(s, "hi\n", 3) != 3) die("往终端写");
  show("规范模式下写 hi 与换行，另一端读到", buf, slurp(m, buf, sizeof buf));

  /* 输入方向：另一端送来的退格要由行规程处理掉，程序读到的是编辑之后的那一行。
     0x7f 是擦除字符，所以 ab 退格 c 换行，程序应当读到 ac 加换行。 */
  if (write(m, "ab\x7f""c\n", 5) != 5) die("往伪终端主端写");
  show("规范模式下送 a b 退格 c 换行，程序读到", buf, slurp(s, buf, sizeof buf));

  /* 换成原始模式：行规程的处理全部关掉，字节原样进出。 */
  struct termios t1 = t0;
  tcflush(m, TCIFLUSH);                 /* 把规范模式下回显出来的那一份先倒掉 */
  cfmakeraw(&t1);
  if (tcsetattr(s, TCSANOW, &t1)) die("改终端属性");
  printf("原始模式下：ICANON=%d ECHO=%d OPOST=%d\n",
         !!(t1.c_lflag & ICANON), !!(t1.c_lflag & ECHO), !!(t1.c_oflag & OPOST));
  if (write(s, "hi\n", 3) != 3) die("往终端写");
  show("原始模式下写 hi 与换行，另一端读到", buf, slurp(m, buf, sizeof buf));
  if (write(m, "ab\x7f""c", 4) != 4) die("往伪终端主端写");
  show("原始模式下送 a b 退格 c，程序读到", buf, slurp(s, buf, sizeof buf));

  /* 窗口大小这类配置不是数据，走的是 ioctl 这条路。 */
  struct winsize w;
  if (ioctl(s, TIOCGWINSZ, &w)) die("问窗口大小");
  printf("刚开出来的伪终端窗口是 %d 行 %d 列\n", w.ws_row, w.ws_col);
  w.ws_row = 24;
  w.ws_col = 80;
  if (ioctl(s, TIOCSWINSZ, &w)) die("设窗口大小");
  memset(&w, 0, sizeof w);
  if (ioctl(s, TIOCGWINSZ, &w)) die("再问窗口大小");
  printf("用 ioctl 设成 24 行 80 列之后再问，答的是 %d 行 %d 列\n", w.ws_row, w.ws_col);
  close(m);
  close(s);
  return 0;
}
