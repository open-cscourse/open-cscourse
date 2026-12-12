/* 三种有符号编码的编解码，用八位宽度做实验。 */
#ifndef CODE_H
#define CODE_H

/* 每种编码能表示的最小值与最大值，以及把值编成位模式、把位模式解回值。
   原码与反码都有两个零，enc 给出的是正零那一个。 */
struct coding {
  const char *name;
  int lo, hi;
  unsigned char (*enc)(int v);
  int (*dec)(unsigned char p);
};

extern const struct coding sign_magnitude; /* 原码 */
extern const struct coding ones_complement; /* 反码 */
extern const struct coding twos_complement; /* 补码 */

/* 对一种编码，枚举所有和仍然可表示的数对，数一数朴素的八位二进制加法器
   给出的位模式是不是正好是这个和的编码。*/
void adder_score(const struct coding *c, long *total, long *good);

#endif
