// 第 3 步：一个表项的四样东西打成结构体，键不再限于事先列好的那几个。
// 柔性数组成员让头部和键一次分配出来，与键另外分配一次的写法逐项对比。
// 编译运行：cc -std=c11 -O2 -o w3 w3.c && ./w3 fam < 文本
#include <malloc.h>                            // malloc_usable_size 是 glibc 的扩展
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { WMAX = 32, MAXKEY = 4096 };

// 键和它的三项元数据放在一起，柔性数组成员必须是最后一个成员，而且结构体还得有别的成员。
struct fam_entry {
  uint32_t hash;                               // 键的哈希，先比它可以省下大多数次键比较
  int32_t count;
  uint16_t len;
  char key[];                                  // 长度写在 len 里，这里不占 sizeof
};

// 对照组：键另外分配一块，结构体里只存指向它的指针。
struct split_entry {
  uint32_t hash;
  int32_t count;
  uint16_t len;
  char *key;
};

struct summary { long long words, distinct, probes, cmps; };   // 小结构体，按值传递很自然

static struct fam_entry *fam_tab[MAXKEY];
static struct split_entry *split_tab[MAXKEY];
static int ntab;
static struct summary sum;
static long allocs, asked, used;               // 分配了几次，要了多少字节，实际占了多少字节

static void *xmalloc(size_t n) {
  void *p = malloc(n);
  if (p == NULL) { fprintf(stderr, "内存不足\n"); exit(1); }
  allocs++;
  asked += (long)n;
  used += (long)malloc_usable_size(p);         // 分配器实际交出来的那一块有多大
  return p;
}

static uint32_t hash(const char *s, size_t n) {            // FNV-1a
  uint32_t h = 2166136261u;
  for (size_t i = 0; i < n; i++) h = (h ^ (unsigned char)s[i]) * 16777619u;
  return h;
}

static int32_t *fam_slot(const char *w, size_t len) {
  uint32_t h = hash(w, len);
  for (int i = 0; i < ntab; i++) {
    sum.probes++;
    if (fam_tab[i]->hash != h) continue;                   // 哈希不同，键一定不同
    sum.cmps++;
    if (fam_tab[i]->len == len && memcmp(fam_tab[i]->key, w, len) == 0)
      return &fam_tab[i]->count;
  }
  struct fam_entry *e = xmalloc(sizeof *e + len + 1);      // 头部与键，一次分配
  e->hash = h;
  e->count = 0;
  e->len = (uint16_t)len;
  memcpy(e->key, w, len + 1);
  fam_tab[ntab++] = e;
  sum.distinct++;
  return &e->count;
}

static int32_t *split_slot(const char *w, size_t len) {
  uint32_t h = hash(w, len);
  for (int i = 0; i < ntab; i++) {
    sum.probes++;
    if (split_tab[i]->hash != h) continue;
    sum.cmps++;
    if (split_tab[i]->len == len && memcmp(split_tab[i]->key, w, len) == 0)
      return &split_tab[i]->count;
  }
  struct split_entry *e = xmalloc(sizeof *e);              // 头部一次
  e->key = xmalloc(len + 1);                               // 键再一次
  e->hash = h;
  e->count = 0;
  e->len = (uint16_t)len;
  memcpy(e->key, w, len + 1);
  split_tab[ntab++] = e;
  sum.distinct++;
  return &e->count;
}

static void bump_by_pointer(struct summary *s) { s->words++; }   // 改的是调用者的那一个
static void bump_by_value(struct summary s) { s.words++; }       // 改的是副本，调用者看不见

int main(int argc, char **argv) {
  int fam = argc > 1 && argv[1][0] == 'f';
  char word[WMAX];
  size_t len = 0;
  for (;;) {
    int c = getchar();
    if ((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')) {
      if (len + 1 < sizeof word) word[len++] = (char)(c | 0x20);
    } else {
      if (len > 0) {
        word[len] = '\0';
        bump_by_pointer(&sum);
        bump_by_value(sum);                    // 调一千次也不会让 sum.words 多加一次
        if (ntab < MAXKEY) ++*(fam ? fam_slot(word, len) : split_slot(word, len));
        len = 0;
      }
      if (c == EOF) break;
    }
  }
  printf("mode=%s words=%lld distinct=%lld probes=%lld cmps=%lld\n",
         fam ? "fam" : "split", sum.words, sum.distinct, sum.probes, sum.cmps);
  printf("allocs=%ld asked=%ld used=%ld\n", allocs, asked, used);
  printf("sizeof fam=%zu off_key=%zu sizeof split=%zu sizeof summary=%zu ptr=%zu\n",
         sizeof(struct fam_entry), offsetof(struct fam_entry, key),
         sizeof(struct split_entry), sizeof(struct summary), sizeof(struct summary *));
  for (int i = 0; i < ntab && i < 5; i++)
    printf("%s=%ld ", fam ? fam_tab[i]->key : split_tab[i]->key,
           (long)(fam ? fam_tab[i]->count : split_tab[i]->count));
  printf("\n");
  return 0;
}
