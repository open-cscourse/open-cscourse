#include "bits.h"
#include <string.h>

uint32_t f32_bits(float x) {
  uint32_t u;
  memcpy(&u, &x, 4);   /* 用 memcpy 搬位模式，不用指针强制转换，后者违反严格别名规则 */
  return u;
}

float f32_from(uint32_t u) {
  float x;
  memcpy(&x, &u, 4);
  return x;
}

void f32_fields(float x, char *buf) {
  uint32_t u = f32_bits(x);
  int k = 0;
  for (int i = 31; i >= 0; i--) {
    buf[k++] = (char)('0' + ((u >> i) & 1));
    if (i == 31 || i == 23)
      buf[k++] = ' ';   /* 在符号位之后、阶码之后各插一个空格，把三段分开 */
  }
  buf[k] = '\0';
}

const char *f32_kind(float x) {
  uint32_t u = f32_bits(x);
  uint32_t e = (u >> 23) & 0xff, t = u & 0x7fffff;
  if (e == 0xff)
    return t == 0 ? "无穷" : "非数";
  if (e == 0)
    return t == 0 ? "零" : "非规格化数";
  return "规格化数";
}
