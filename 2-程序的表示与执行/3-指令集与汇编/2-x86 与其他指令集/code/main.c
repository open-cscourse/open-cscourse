// 测试驱动，用法为 ./sN [v] [m32] [file=路径 | 十六进制机器码 ...]
// 机器码可以逐字节给出，也可以把若干字节连写成一个参数；file= 则直接读一段二进制。
// 驱动从头到尾反复调用 ilen，把每条指令的长度打印出来，最后调用各步自己的 summary。
#include "x86len.h"

int mode32, nbytes, ninst;
static uint8_t buf[1 << 20];
static int verbose;

int main(int argc, char **argv) {
  int n = 0;
  for (int i = 1; i < argc; i++) {
    if (strcmp(argv[i], "v") == 0) verbose = 1;
    else if (strcmp(argv[i], "m32") == 0) mode32 = 1;
    else if (strncmp(argv[i], "file=", 5) == 0) {
      FILE *f = fopen(argv[i] + 5, "rb");
      if (!f) { printf("cannot open %s\n", argv[i] + 5); return 1; }
      n += (int)fread(buf + n, 1, sizeof buf - (size_t)n, f);
      fclose(f);
    } else
      for (const char *s = argv[i]; s[0] && s[1]; s += 2)   // 两个十六进制数字一个字节
        buf[n++] = (uint8_t)strtoul((char[]){s[0], s[1], 0}, 0, 16);
  }
  nbytes = n;
  for (int at = 0; at < n;) {
    Inst o;
    int len = ilen(buf + at, n - at, &o);
    if (!len) { printf("stopped=%s at=%d byte=%02x\n", o.why, at, buf[at]); return 1; }
    if (verbose)                                            // 逐条打印七段各占多少字节
      printf("#%d len=%d pfx=%d rex=%d opc=%d modrm=%d sib=%d disp=%d imm=%d\n",
             ninst, len, o.prefix, o.rex, o.opcode, o.modrm, o.sib, o.disp, o.imm);
    ninst++;
    at += len;
  }
  printf("n=%d bytes=%d", ninst, nbytes);
  summary();
  printf("\n");
  return 0;
}
