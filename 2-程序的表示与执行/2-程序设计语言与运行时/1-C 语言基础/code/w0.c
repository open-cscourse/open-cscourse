// 第 0 步：最小的词频统计器。键是不超过四个字节的单词，打进一个 32 位无符号整数里，
// 表是一个长度固定的数组，查找就是从头比到尾。编译运行：cc -std=c11 -O2 -o w0 w0.c && ./w0 < 文本
#include <limits.h>
#include <stdint.h>
#include <stdio.h>

enum { NKEY = 5, KMAX = 4 };                   // 表里有几个键，以及一个键最多几个字节

// 一个键的各个字节从低位往高位排：'t' 占第 0 到 7 位，'h' 占第 8 到 15 位，依此类推。
static const uint32_t key[NKEY] = {
  0x00656874,                                  // "the"
  0x0000666f,                                  // "of"
  0x00646e61,                                  // "and"
  0x00006f74,                                  // "to"
  0x74616874,                                  // "that"
};
static int32_t count[NKEY];                    // 与 key 一一对应的计数器
static int64_t words, dropped;                 // 读到的单词数，以及因为太长而放弃的个数

// 左移的位数不得达到左操作数的宽度，否则行为未定义。标准只保证 int 有 16 位，
// 所以下面那个移 24 位的表达式必须写在宽度确定的类型上。
_Static_assert(sizeof(uint32_t) * CHAR_BIT == 32, "uint32_t 应当正好 32 位");

static void bump(uint32_t w) {                 // 线性查找：表只有几项，逐个比较就够
  for (int i = 0; i < NKEY; i++)
    if (key[i] == w) { count[i]++; return; }
}

int main(void) {
  uint32_t w = 0;                              // 正在拼的键
  int len = 0;                                 // 它已经有几个字节
  for (;;) {
    int c = getchar();
    if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')) {
      if (len < KMAX) w |= (uint32_t)(c | 0x20) << (8 * len);   // 置第 len 个字节，顺带转小写
      len++;
    } else {
      if (len > 0) {                           // 一个单词到此为止
        words++;
        if (len <= KMAX) bump(w); else dropped++;
        w = 0;
        len = 0;
      }
      if (c == EOF) break;
    }
  }
  printf("words=%lld dropped=%lld", (long long)words, (long long)dropped);
  for (int i = 0; i < NKEY; i++) printf(" k%d=%ld", i, (long)count[i]);
  printf("\nCHAR_BIT=%d sizeof char=%zu short=%zu int=%zu long=%zu llong=%zu ptr=%zu\n",
         CHAR_BIT, sizeof(char), sizeof(short), sizeof(int), sizeof(long),
         sizeof(long long), sizeof(void *));
  printf("int_bits=%zu INT_MAX=%d standard_min_INT_MAX=%d\n",
         sizeof(int) * CHAR_BIT, INT_MAX, 32767);
  return 0;
}
