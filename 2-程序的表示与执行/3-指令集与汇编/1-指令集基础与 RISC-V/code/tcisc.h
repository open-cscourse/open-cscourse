// tCISC：一套玩具复杂指令集，第 2 步把它的程序翻译过来执行，第 3 步直接解释它。
// 指令变长，运算指令可以直接带内存操作数，寻址方式有自增和基址加变址加偏移两种，
// 循环由一条“减一再判断”的指令承担。它的 8 个寄存器 r0 到 r7 对应本机的 x8 到 x15。
#ifndef TCISC_H
#define TCISC_H
#include "isa.h"

enum { TC_LDI = 1, TC_ADDP, TC_ADDX, TC_ST, TC_DBNZ, TC_HALT };
#define TC_REG(r) (8 + (r))            // tCISC 的寄存器在本机寄存器里的位置

typedef struct {
  int op, r, b, i, len;                // 操作码、目的与基址变址寄存器、字节数
  int32_t d;                           // 立即数或偏移
} TC;

// 按字节地址从按字存放的存储器里取一个字节。指令的各个字节按小端次序排列。
static inline int tc_byte(const uint32_t *m, uint32_t at) {
  return (int)(m[at / 4 % MEMWORDS] >> (at % 4 * 8) & 0xff);
}

// 译码一条 tCISC 指令。取到操作码才知道这条指令有多长，所以下一条指令的地址也才定下来。
static inline TC tc_decode(const uint32_t *m, uint32_t at) {
  TC t = { tc_byte(m, at), 0, 0, 0, 1, 0 };
  int f = tc_byte(m, at + 1);
  switch (t.op) {
    case TC_LDI:                                 // 4 字节，把 16 位立即数装进 r
      t.r = f; t.len = 4;
      t.d = (int16_t)(tc_byte(m, at + 2) | tc_byte(m, at + 3) << 8); break;
    case TC_ADDP:                                 // 2 字节，r 加上 M[b]，然后 b 加 4
      t.r = f >> 4; t.b = f & 15; t.len = 2; break;
    case TC_ADDX:                                 // 5 字节，r 加上 M[b + i*4 + d]
      t.r = f >> 4; t.b = f & 15; t.i = tc_byte(m, at + 2);
      t.d = (int16_t)(tc_byte(m, at + 3) | tc_byte(m, at + 4) << 8); t.len = 5; break;
    case TC_ST:                                   // 4 字节，把 r 存进 M[b + d]
      t.r = f >> 4; t.b = f & 15;
      t.d = (int16_t)(tc_byte(m, at + 2) | tc_byte(m, at + 3) << 8); t.len = 4; break;
    case TC_DBNZ:                                 // 4 字节，r 减一，不为零就跳转
      t.r = f; t.len = 4;
      t.d = (int16_t)(tc_byte(m, at + 2) | tc_byte(m, at + 3) << 8); break;
    default: t.op = TC_HALT; break;               // 1 字节，停机
  }
  return t;
}
#endif
