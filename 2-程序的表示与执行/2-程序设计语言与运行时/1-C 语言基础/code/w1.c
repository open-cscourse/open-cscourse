// 第 1 步：键变成以零结尾的字节序列，于是键的长度不再受限。strlen 与 strcmp 在这里自己写一遍，
// 顺便把它们的代价数出来。编译运行：cc -std=c11 -O2 -o w1 w1.c && ./w1 fast < 文本
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>

enum { NKEY = 8, WMAX = 32, LONGLEN = 4096 }; // 表里有几个键，单词缓冲区多大，长键多长

static const char *const key[NKEY] = {
  "the", "of", "and", "to", "that", "pointer", "structure", "compiler",
};
static int32_t count[NKEY];
static size_t keylen[NKEY];                    // 启动时数一次，之后直接用
static char word[WMAX];                        // 当前单词，末尾那个零也要占一个字节
static long long words, scanned;               // 读到的单词数，以及 my_strlen 扫过的字节数

// 字符串的长度不记在任何地方，只能一个字节一个字节地找那个结尾的零，代价与长度成正比。
static size_t my_strlen(const char *s) {
  const char *p = s;
  while (*p != '\0') p++;
  scanned += p - s + 1;                        // 连结尾的零一起，这一次调用读了这么多字节
  return (size_t)(p - s);
}

// 逐字节比较，到第一个不同的字节或者到结尾的零为止。按无符号字节相减，结果才与 char 有没有符号无关。
static int my_strcmp(const char *a, const char *b) {
  while (*a != '\0' && *a == *b) { a++; b++; }
  return (int)(unsigned char)*a - (int)(unsigned char)*b;
}

// 先比长度再比内容，长度不同就不必比内容。这个版本每查一次表就把键重新数一遍。
static int lookup_slow(const char *w, size_t len) {
  for (int i = 0; i < NKEY; i++)
    if (my_strlen(key[i]) == len && my_strcmp(key[i], w) == 0) return i;
  return -1;
}

// 同一件事，长度改用启动时数好的 keylen。
static int lookup_fast(const char *w, size_t len) {
  for (int i = 0; i < NKEY; i++)
    if (keylen[i] == len && my_strcmp(key[i], w) == 0) return i;
  return -1;
}

static unsigned sum_slow(const char *s) {      // 把长度数在循环条件里，每一轮都重新数一遍
  unsigned h = 0;
  for (size_t i = 0; i < my_strlen(s); i++) h += (unsigned char)s[i];
  return h;
}

static unsigned sum_fast(const char *s) {      // 长度只数一遍
  unsigned h = 0;
  size_t n = my_strlen(s);
  for (size_t i = 0; i < n; i++) h += (unsigned char)s[i];
  return h;
}

#pragma GCC diagnostic ignored "-Wsizeof-array-argument"
// 形参写成数组的样子也没有用，它退化成了指针，sizeof 给出的是指针的大小。
// gcc 默认就为这个写法给出 -Wsizeof-array-argument 警告，这里把它关掉只为了把那个数打印出来。
static size_t sizeof_in_param(char buf[WMAX]) { return sizeof buf; }

static char longkey[LONGLEN + 1];              // 一个 4096 字节的键，用来看线性代价怎样变成平方

int main(int argc, char **argv) {
  const char *mode = argc > 1 ? argv[1] : "fast";
  for (int i = 0; i < NKEY; i++) keylen[i] = my_strlen(key[i]);
  long long startup = scanned;                 // 启动时数长度扫过的字节数
  if (my_strcmp(mode, "qslow") == 0 || my_strcmp(mode, "qfast") == 0) {
    for (int i = 0; i < LONGLEN; i++) longkey[i] = (char)('a' + i % 26);
    unsigned h = my_strcmp(mode, "qslow") == 0 ? sum_slow(longkey) : sum_fast(longkey);
    long long used = scanned - startup;
    printf("mode=%s len=%d sum=%u scanned=%lld\n", mode, LONGLEN, h, used);
    return 0;
  }
  int slow = my_strcmp(mode, "slow") == 0;
  size_t len = 0;
  for (;;) {
    int c = getchar();
    if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')) {
      if (len + 1 < sizeof word) word[len++] = (char)(c | 0x20);
    } else {
      if (len > 0) {
        word[len] = '\0';                      // 留出来的那个字节派上了用场
        words++;
        int i = slow ? lookup_slow(word, len) : lookup_fast(word, len);
        if (i >= 0) count[i]++;
        len = 0;
      }
      if (c == EOF) break;
    }
  }
  printf("mode=%s words=%lld startup=%lld scanned=%lld", mode, words, startup, scanned - startup);
  for (int i = 0; i < NKEY; i++) printf(" %s=%ld", key[i], (long)count[i]);
  const char *p = word;
  const int32_t *q = count;
  const char *const *r = key;
  printf("\nsizeof arr=%zu ptr=%zu param=%zu step char=%td int32=%td ptr=%td\n",
         sizeof word, sizeof p, sizeof_in_param(word),
         (const char *)(p + 1) - (const char *)p,
         (const char *)(q + 1) - (const char *)q,
         (const char *)(r + 1) - (const char *)r);
  printf("strlen=%zu bytes=%zu same=%d decay=%d\n",
         keylen[6], keylen[6] + 1, key[6][2] == *(key[6] + 2), key == &key[0]);
  return 0;
}
