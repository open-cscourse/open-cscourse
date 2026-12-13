// 第 4 步：把哈希、比较、取长度和打印四件事抽成函数指针，同一套容器既装字符串键也装整数键。
// 排序直接用标准库的 qsort，它正是靠函数指针做到通用的。
// 编译运行：cc -std=c11 -O2 -o w4 w4.c && ./w4 words < 文本
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { WMAX = 32, MAXKEY = 4096, TOPN = 5 };

struct entry {
  uint32_t hash;
  int32_t count;
  uint16_t len;                                // 键占多少字节，字符串键把结尾的零算在内
  char key[];
};

// 一组函数指针就是一个键类型的全部行为，容器只认这组指针，不认键的类型。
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

static long long probes, cmps;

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
static uint32_t i32_hash(const void *key, size_t n) { return str_hash(key, n); }
static int i32_equal(const void *a, const void *b, size_t n) { return memcmp(a, b, n); }
static void i32_show(const void *key) {
  int32_t v;
  memcpy(&v, key, sizeof v);                   // 键不一定对齐，照搬字节最稳妥
  printf("%d", v);
}

static const struct ops str_ops = { str_len, str_hash, str_equal, str_show };
static const struct ops i32_ops = { i32_len, i32_hash, i32_equal, i32_show };

static struct entry *new_entry(struct map *m, const void *key, size_t n, uint32_t h) {
  struct entry *e = malloc(sizeof *e + n);
  if (e == NULL) { fprintf(stderr, "内存不足\n"); exit(1); }
  e->hash = h;
  e->count = 0;
  e->len = (uint16_t)n;
  memcpy(e->key, key, n);
  m->tab[m->n++] = e;
  return e;
}

// 通用版本：每个单词都要经过三次间接调用，编译器既不知道跳到哪里，也就无从内联。
static int32_t *map_slot(struct map *m, const void *key) {
  size_t n = m->ops->len(key);
  uint32_t h = m->ops->hash(key, n);
  for (int i = 0; i < m->n; i++) {
    probes++;
    struct entry *e = m->tab[i];
    if (e->hash != h || e->len != n) continue;
    cmps++;
    if (m->ops->equal(e->key, key, n) == 0) return &e->count;
  }
  return &new_entry(m, key, n, h)->count;
}

// 对照版本：同样的代码，三个函数按名字直接调用，于是全部被内联进来。
static int32_t *direct_slot(struct map *m, const void *key) {
  size_t n = str_len(key);
  uint32_t h = str_hash(key, n);
  for (int i = 0; i < m->n; i++) {
    probes++;
    struct entry *e = m->tab[i];
    if (e->hash != h || e->len != n) continue;
    cmps++;
    if (str_equal(e->key, key, n) == 0) return &e->count;
  }
  return &new_entry(m, key, n, h)->count;
}

// qsort 的比较函数收到的是指向数组元素的指针，而元素本身就是指针，所以要解引用两次。
static int by_count(const void *a, const void *b) {
  const struct entry *x = *(struct entry *const *)a;
  const struct entry *y = *(struct entry *const *)b;
  if (x->count != y->count) return (x->count < y->count) - (x->count > y->count);
  return memcmp(x->key, y->key, x->len < y->len ? x->len : y->len);
}

static struct map words = { &str_ops, 0, { NULL } };
static struct map lens = { &i32_ops, 0, { NULL } };

static void report(struct map *m, const char *tag) {
  qsort(m->tab, (size_t)m->n, sizeof m->tab[0], by_count);
  printf("%s distinct=%d probes=%lld cmps=%lld top=", tag, m->n, probes, cmps);
  for (int i = 0; i < m->n && i < TOPN; i++) {
    m->ops->show(m->tab[i]->key);
    printf(":%d ", m->tab[i]->count);
  }
  printf("\n");
}

// 读一遍输入，每个单词交给 slot 指定的那个查表函数。
static long long scan(int32_t *(*slot)(struct map *, const void *), struct map *m, int by_len) {
  char word[WMAX];
  size_t len = 0;
  long long words_seen = 0;
  for (;;) {
    int c = getchar();
    if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')) {
      if (len + 1 < sizeof word) word[len++] = (char)(c | 0x20);
    } else {
      if (len > 0) {
        word[len] = '\0';
        words_seen++;
        if (by_len) {
          int32_t k = (int32_t)len;
          ++*slot(m, &k);                      // 同一套容器，键换成了一个整数
        } else {
          ++*slot(m, word);
        }
        len = 0;
      }
      if (c == EOF) break;
    }
  }
  return words_seen;
}

static int run_words(void)  { long long w = scan(map_slot, &words, 0);
                              printf("words=%lld ", w); report(&words, "generic"); return 0; }
static int run_direct(void) { long long w = scan(direct_slot, &words, 0);
                              printf("words=%lld ", w); report(&words, "direct"); return 0; }
static int run_lens(void)   { long long w = scan(map_slot, &lens, 1);
                              printf("words=%lld ", w); report(&lens, "lens"); return 0; }

// 命令分派表：一个函数指针数组代替一长串 if 或 switch。
static const struct command { const char *name; int (*run)(void); } commands[] = {
  { "words", run_words }, { "direct", run_direct }, { "lens", run_lens },
};

int main(int argc, char **argv) {
  const char *name = argc > 1 ? argv[1] : "words";
  for (size_t i = 0; i < sizeof commands / sizeof commands[0]; i++)
    if (strcmp(name, commands[i].name) == 0) return commands[i].run();
  fprintf(stderr, "未知的命令 %s\n", name);
  return 1;
}
