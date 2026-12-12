/* 三种有符号编码，以及拿同一个二进制加法器去跑它们的结果。 */
#include "code.h"

/* 原码用最高位记符号，余下七位记绝对值。 */
static unsigned char sm_enc(int v) {
  return v < 0 ? (unsigned char)(0x80 | (unsigned)(-v)) : (unsigned char)v;
}
static int sm_dec(unsigned char p) {
  return (p & 0x80) ? -(int)(p & 0x7f) : (int)p;
}

/* 反码的负数由它的相反数按位取反得到。 */
static unsigned char oc_enc(int v) {
  return v < 0 ? (unsigned char)~(unsigned)(-v) : (unsigned char)v;
}
static int oc_dec(unsigned char p) {
  return (p & 0x80) ? -(int)(unsigned char)~p : (int)p;
}

/* 补码只把最高位的权重改成 -2^7，其余位的权重照旧。 */
static unsigned char tc_enc(int v) {
  return (unsigned char)(v & 0xff);
}
static int tc_dec(unsigned char p) {
  return (int)(p & 0x7f) - ((p & 0x80) ? 128 : 0);
}

const struct coding sign_magnitude = {"原码", -127, 127, sm_enc, sm_dec};
const struct coding ones_complement = {"反码", -127, 127, oc_enc, oc_dec};
const struct coding twos_complement = {"补码", -128, 127, tc_enc, tc_dec};

void adder_score(const struct coding *c, long *total, long *good) {
  *total = 0;
  *good = 0;
  for (int x = c->lo; x <= c->hi; x++)
    for (int y = c->lo; y <= c->hi; y++) {
      int s = x + y;
      if (s < c->lo || s > c->hi) continue; /* 和超出范围的不算，那是溢出 */
      (*total)++;
      /* 朴素的加法器把两个位模式当成无符号数相加，进位扔掉。 */
      unsigned char got = (unsigned char)((c->enc(x) + c->enc(y)) & 0xff);
      if (c->dec(got) == s) (*good)++;
    }
}
