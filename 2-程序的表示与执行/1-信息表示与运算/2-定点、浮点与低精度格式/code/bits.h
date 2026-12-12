/* 查看一个单精度数的位模式，并把它按符号、阶码、尾数三段拆开。 */
#ifndef BITS_H
#define BITS_H
#include <stdint.h>

uint32_t f32_bits(float x);     /* 取出单精度数的 32 位位模式 */
float f32_from(uint32_t u);     /* 按给定的位模式造出一个单精度数 */
/* 把 x 的三段写成 "0 10000010 00010110011001100110011" 这样的二进制串，buf 至少 44 字节 */
void f32_fields(float x, char *buf);
const char *f32_kind(float x);  /* 按阶码与尾数判断 x 属于五类取值中的哪一类 */

#endif
