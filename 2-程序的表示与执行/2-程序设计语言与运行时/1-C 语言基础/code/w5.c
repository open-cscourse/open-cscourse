// 第 5 步：加上命令行参数，前面几步攒下来的东西成为一个真能用的工具。
// 用 -std=c11 严格按标准编译时，glibc 要见到这个宏才把 POSIX 的 getopt 露出来。
#define _POSIX_C_SOURCE 200809L
// 编译运行：cc -std=c11 -O2 -o w5 w5.c && ./w5 -n 3 < 文本
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

enum { WMAX = 32, MAXKEY = 4096 };

struct entry {
  uint32_t hash;
  int32_t count;
  uint16_t len;
  char key[];
};

struct ops {
  size_t (*len)(const void *key);
  uint32_t (*hash)(const void *key, size_t n);
  int (*equal)(const void *a, const void *b, size_t n);
  void (*show)(const void *key);
};

struct map {
  const struct ops *ops;
  int n;
  struct entry *tab[MAXKEY];
};

static size_t str_len(const void *key) { return strlen(key) + 1; }
static uint32_t str_hash(const void *key, size_t n) {
  const unsigned char *s = key;
  uint32_t h = 2166136261u;
  for (size_t i = 0; i < n; i++) h = (h ^ s[i]) * 16777619u;
  return h;
}
static int str_equal(const void *a, const void *b, size_t n) { return memcmp(a, b, n); }
static void str_show(const void *key) { printf("%s", (const char *)key); }

static size_t i32_len(const void *key) { (void)key; return sizeof(int32_t); }
static void i32_show(const void *key) {
  int32_t v;
  memcpy(&v, key, sizeof v);
  printf("%d", v);
}

static const struct ops str_ops = { str_len, str_hash, str_equal, str_show };
static const struct ops i32_ops = { i32_len, str_hash, str_equal, i32_show };

static int32_t *map_slot(struct map *m, const void *key) {
  size_t n = m->ops->len(key);
  uint32_t h = m->ops->hash(key, n);
  for (int i = 0; i < m->n; i++) {
    struct entry *e = m->tab[i];
    if (e->hash == h && e->len == n && m->ops->equal(e->key, key, n) == 0) return &e->count;
  }
  struct entry *e = malloc(sizeof *e + n);
  if (e == NULL || m->n == MAXKEY) { fprintf(stderr, "表满或内存不足\n"); exit(1); }
  e->hash = h;
  e->count = 0;
  e->len = (uint16_t)n;
  memcpy(e->key, key, n);
  m->tab[m->n++] = e;
  return &e->count;
}

static int by_count(const void *a, const void *b) {
  const struct entry *x = *(struct entry *const *)a;
  const struct entry *y = *(struct entry *const *)b;
  if (x->count != y->count) return (x->count < y->count) - (x->count > y->count);
  return memcmp(x->key, y->key, x->len < y->len ? x->len : y->len);
}

static void usage(const char *prog) {
  fprintf(stderr, "用法：%s [-lv] [-n 条数] [-m 最短长度] [单词 ...] < 文本\n", prog);
}

int main(int argc, char *argv[]) {
  int topn = 5, minlen = 1, by_len = 0, verbose = 0, opt;
  // 说明串里每个字母是一个合法选项，字母后面的冒号表示这个选项必须带一个参数。
  while ((opt = getopt(argc, argv, "hln:m:v")) != -1) {
    switch (opt) {
    case 'l': by_len = 1; break;
    case 'n': topn = atoi(optarg); break;      // optarg 指向这个选项的参数
    case 'm': minlen = atoi(optarg); break;
    case 'v': verbose = 1; break;
    case 'h': usage(argv[0]); return 0;
    default: usage(argv[0]); return 2;         // getopt 遇到不认识的选项，返回 '?' 并已报过错
    }
  }
  if (verbose)                                 // 选项处理完之后，argv[optind] 起是普通参数
    fprintf(stderr, "argc=%d prog=%s optind=%d n=%d m=%d l=%d rest=%d\n",
            argc, argv[0], optind, topn, minlen, by_len, argc - optind);

  static struct map words = { &str_ops, 0, { NULL } };
  static struct map lens = { &i32_ops, 0, { NULL } };
  struct map *m = by_len ? &lens : &words;
  char word[WMAX];
  size_t len = 0;
  long long seen = 0;
  for (;;) {
    int c = getchar();
    if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')) {
      if (len + 1 < sizeof word) word[len++] = (char)(c | 0x20);
    } else {
      if (len > 0) {
        word[len] = '\0';
        seen++;
        if (len >= (size_t)minlen) {
          if (by_len) { int32_t k = (int32_t)len; ++*map_slot(m, &k); }
          else ++*map_slot(m, word);
        }
        len = 0;
      }
      if (c == EOF) break;
    }
  }
  printf("words=%lld distinct=%d\n", seen, m->n);
  if (optind < argc) {                         // 给了普通参数，就只报告这几个词
    for (int i = optind; i < argc; i++) {
      int32_t k = (int32_t)atoi(argv[i]);      // 没出现过的键查出来是 0
      printf("%s=%d\n", argv[i], *map_slot(m, by_len ? (const void *)&k : argv[i]));
    }
    return 0;
  }
  qsort(m->tab, (size_t)m->n, sizeof m->tab[0], by_count);
  for (int i = 0; i < m->n && i < topn; i++) {
    m->ops->show(m->tab[i]->key);
    printf(" %d\n", m->tab[i]->count);
  }
  return 0;
}
