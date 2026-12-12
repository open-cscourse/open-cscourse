/* 第 1 步：字长，以及一个多字节整数的各个字节在内存里按什么次序摆。 */
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include "show.h"

/* 联合体的各个成员从同一个地址开始，所以按 b 读等于逐字节检查 u 的对象表示。 */
union word {
  uint32_t u;
  unsigned char b[4];
};

/* 把一个 32 位整数按大端次序写进报文，高位字节放在地址最低处。 */
static void put_be32(unsigned char *p, uint32_t v) {
  p[0] = (unsigned char)(v >> 24);
  p[1] = (unsigned char)(v >> 16);
  p[2] = (unsigned char)(v >> 8);
  p[3] = (unsigned char)v;
}

/* 按大端次序读回来。这两个函数都只做移位和按位或，与本机字节序无关。 */
static uint32_t get_be32(const unsigned char *p) {
  return (uint32_t)p[0] << 24 | (uint32_t)p[1] << 16 | (uint32_t)p[2] << 8 | p[3];
}

int main(void) {
  union word w = {.u = 0x01020304u};
  printf("order=");
  show_bytes(w.b, sizeof w.b);
  printf(" little=%d\n", w.b[0] == 0x04);

  printf("sizeof char=%zu short=%zu int=%zu long=%zu llong=%zu ptr=%zu\n",
         sizeof(char), sizeof(short), sizeof(int), sizeof(long),
         sizeof(long long), sizeof(void *));

  /* 发一个长度字段，长度是 1。照搬内存里的四个字节是最省事的写法。 */
  unsigned char wire[4];
  uint32_t len = 1;
  memcpy(wire, &len, sizeof len);
  printf("raw=");
  show_bytes(wire, sizeof wire);
  /* 收方是一台大端机器，它按自己的次序把这四个字节拼回去，于是读出了另一个数。 */
  printf(" peer_reads=%u\n", get_be32(wire));

  /* 改成两端都按大端写、按大端读，同一段代码在两种机器上都给出 1；
     而照搬字节的那条路在同一段报文上仍然给出另一个数。 */
  put_be32(wire, len);
  uint32_t host;
  memcpy(&host, wire, sizeof host);
  printf("be=");
  show_bytes(wire, sizeof wire);
  printf(" by_be=%u by_memcpy=%u\n", get_be32(wire), host);
  return 0;
}
