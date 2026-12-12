/* 隐藏层可以选用的几种激活函数，写成三种形式：连续标号的 switch、七个连着的 if，
   以及标号稀疏的 switch。编号连续时编译器有机会用跳转表，稀疏时只能逐个比较。 */
#include "act.h"
#include "nn.h"

int activate(int kind, int v) {
  switch (kind) {
  case ACT_IDENT: return v;
  case ACT_RELU:  return v > 0 ? v : 0;
  case ACT_RELU6: return v > (6 << SHIFT) ? (6 << SHIFT) : (v > 0 ? v : 0);
  case ACT_ABS:   return v < 0 ? -v : v;
  case ACT_STEP:  return v > 0 ? (1 << SHIFT) : 0;
  case ACT_HALF:  return v >> 1;
  case ACT_NEG:   return -v;
  default:        return 0;
  }
}

int activate_chain(int kind, int v) {
  if (kind == ACT_IDENT) return v;
  if (kind == ACT_RELU)  return v > 0 ? v : 0;
  if (kind == ACT_RELU6) return v > (6 << SHIFT) ? (6 << SHIFT) : (v > 0 ? v : 0);
  if (kind == ACT_ABS)   return v < 0 ? -v : v;
  if (kind == ACT_STEP)  return v > 0 ? (1 << SHIFT) : 0;
  if (kind == ACT_HALF)  return v >> 1;
  if (kind == ACT_NEG)   return -v;
  return 0;
}

/* 同样七种激活函数，但标号稀疏，跳转表会大到十万项，编译器只能改用比较 */
int activate_sparse(int kind, int v) {
  switch (kind) {
  case 0:      return v;
  case 1:      return v > 0 ? v : 0;
  case 10:     return v > (6 << SHIFT) ? (6 << SHIFT) : (v > 0 ? v : 0);
  case 100:    return v < 0 ? -v : v;
  case 1000:   return v > 0 ? (1 << SHIFT) : 0;
  case 10000:  return v >> 1;
  case 100000: return -v;
  default:     return 0;
  }
}

/* 稀疏那一版用的七个标号 */
const int sparse_kinds[ACT_N] = {0, 1, 10, 100, 1000, 10000, 100000};
