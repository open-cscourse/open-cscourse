/* 第 0 步：同一串字节，换几份约定去读，读出来是几样完全不同的东西。 */
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include "show.h"

/* 本小节从头用到尾的那一串字节。它们现在什么也不是。 */
static const unsigned char buf[8] = {0xe4, 0xb8, 0xad, 0xe6, 0x96, 0x87, 0x21, 0x00};

/* 按 UTF-8 的约定解出一个码位，返回它占了几个字节。首字节前导 1 的个数就是
   这个字符的字节数，后续字节一律以二进制 10 开头，余下的位拼成码位。 */
static int utf8_decode(const unsigned char *p, uint32_t *cp) {
  if (p[0] < 0x80) { *cp = p[0]; return 1; }
  int n = p[0] >= 0xf0 ? 4 : p[0] >= 0xe0 ? 3 : 2;
  uint32_t v = p[0] & (0xffu >> (n + 1));
  for (int i = 1; i < n; i++) v = (v << 6) | (p[i] & 0x3f);
  *cp = v;
  return n;
}

int main(void) {
  printf("bytes=");
  show_bytes(buf, sizeof buf);
  printf(" size=%zu\n", sizeof buf);

  /* 一个字节的十六进制写法就是把它的八个位按四位一组改写，没有做任何算术。 */
  printf("hex=%02x bits=", buf[0]);
  show_bits(buf[0]);
  printf(" dec=%u\n", buf[0]);

  /* 头四个字节按四份不同的约定去读。memcpy 是标准允许的重新解释办法，
     它不要求源地址满足目标类型的对齐要求，也不触犯基于类型的别名规则。 */
  uint32_t u;
  int32_t s;
  float f;
  memcpy(&u, buf, sizeof u);
  memcpy(&s, buf, sizeof s);
  memcpy(&f, buf, sizeof f);
  printf("u32=%u i32=%d f32=%.4g\n", u, s, (double)f);
  printf("latin1=%u,%u,%u,%u\n", buf[0], buf[1], buf[2], buf[3]);

  /* 整串按 UTF-8 读，三个字符占的字节数并不相同。 */
  printf("utf8=%s cp=", (const char *)buf);
  for (size_t i = 0; buf[i] != 0;) {
    uint32_t cp;
    i += (size_t)utf8_decode(buf + i, &cp);
    printf("U+%04X%s", cp, buf[i] ? "," : "");
  }
  printf("\n");

  /* 同一个数量用二进制前缀和十进制前缀报出来并不一样大。 */
  uint64_t n = (uint64_t)1 << 34;
  printf("2^34=%llu GiB=%llu GB=%llu\n", (unsigned long long)n,
         (unsigned long long)(n >> 30), (unsigned long long)(n / 1000000000));
  return 0;
}
