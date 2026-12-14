// 第 5 步：把所有写都变成追加。日志就是存储本身，写哪里都不原地覆盖，只往当前段的末尾放；
// 一张 inode 映射表记住每个文件的 inode 现在在哪一块；后台的清理过程回收被覆盖的旧块。
#include "cfs.h"

enum {
  SEG = 32,                 // 一段 32 个块
  NSEG = 32,                // 一共 32 段，合 1024 个块
  SEGBASE = 64,             // 段区从 64 号块开始
  NF = 8,                   // 文件个数
};

struct lnode { uint32_t size, addr[BSIZE / 4 - 1]; };   // 一个 inode 独占一个块

static struct lnode node[NF];          // 各文件的 inode，内存里的副本
static uint32_t imapv[NF];             // inode 映射表：文件 f 的 inode 块现在在哪一块
static struct { int16_t f, n; } summary[SEGBASE + NSEG * SEG];  // 段摘要：某块属于谁的第几块
static int segfree[NSEG];
static uint32_t frontier;              // 下一个要写的块号
static int cur;                        // 当前正在写的段
static long moved, cleaned, jumps;     // 搬走的活块数、清理过的段数、非顺序写的次数

static void clean(void);
static int cleaning;

static int freesegs(void) {
  int n = 0;
  for (int s = 0; s < NSEG; s++) n += segfree[s];
  return n;
}

static uint32_t lfs_put(const void *buf, int f, int n) {   // 追加一个块到当前段的末尾
  if (cur < 0 || frontier >= (uint32_t)(SEGBASE + (cur + 1) * SEG)) {
    int next = -1;
    for (int s = 0; s < NSEG && next < 0; s++) if (segfree[s]) next = s;
    if (next < 0) { fprintf(stderr, "段区满了\n"); exit(1); }
    cur = next;
    segfree[cur] = 0;
    uint32_t want = (uint32_t)(SEGBASE + cur * SEG);
    if (want != frontier) jumps++;     // 换一段才可能要跳一次，段内始终是顺序写
    frontier = want;
  }
  uint32_t b = frontier++;
  summary[b].f = (int16_t)f;
  summary[b].n = (int16_t)n;
  dwrite(b, buf);
  return b;
}

static void lfs_write(int f, uint32_t n, uint8_t fill) {   // 改写文件 f 的第 n 个块
  uint8_t buf[BSIZE];
  while (!cleaning && freesegs() <= 3) {          // 空闲段快用完了就先清理出几段来
    long before = cleaned;
    clean();
    if (cleaned == before) break;
  }
  memset(buf, fill, sizeof buf);
  node[f].addr[n] = lfs_put(buf, f, (int)n);               // 一、新的数据块追加在末尾
  imapv[f] = lfs_put(&node[f], f, -1);                     // 二、新的 inode 块也追加在末尾
}

// 清理：算出每一段里还剩多少活块，挑最空的一段，把活块搬到当前写入点，整段回收。
static void clean(void) {
  static uint8_t islive[SEGBASE + NSEG * SEG];
  memset(islive, 0, sizeof islive);
  for (int f = 0; f < NF; f++) {
    islive[imapv[f]] = 1;
    for (uint32_t n = 0; n < node[f].size / BSIZE; n++) islive[node[f].addr[n]] = 1;
  }
  int best = -1, bestlive = SEG + 1;
  for (int s = 0; s < NSEG; s++) {
    if (s == cur || segfree[s]) continue;
    int live = 0;
    for (int i = 0; i < SEG; i++) live += islive[SEGBASE + s * SEG + i];
    if (live < bestlive) { bestlive = live; best = s; }
  }
  if (best < 0) return;
  cleaning = 1;
  uint8_t buf[BSIZE];
  int touched[NF] = { 0 };
  for (int i = 0; i < SEG; i++) {                 // 活的数据块一个个搬到当前写入点
    uint32_t b = (uint32_t)(SEGBASE + best * SEG + i);
    if (!islive[b] || summary[b].n < 0) continue;
    dread(b, buf);
    int f = summary[b].f;
    node[f].addr[summary[b].n] = lfs_put(buf, f, summary[b].n);
    touched[f] = 1;
    moved++;
  }
  for (int f = 0; f < NF; f++) {                  // 搬过块的文件，inode 也要重新写一份
    if (!touched[f] && !islive[imapv[f]]) continue;
    if (!touched[f] && (imapv[f] < (uint32_t)(SEGBASE + best * SEG) ||
                        imapv[f] >= (uint32_t)(SEGBASE + (best + 1) * SEG))) continue;
    imapv[f] = lfs_put(&node[f], f, -1);
    moved++;
  }
  segfree[best] = 1;
  cleaned++;
  cleaning = 0;
}

static uint32_t rnd(uint32_t *s) { *s = *s * 1103515245u + 12345u; return (*s >> 16) & 0x7fff; }

int main(int argc, char **argv) {
  const char *path = argc > 1 ? argv[1] : "c5.img";
  int fb = argc > 2 ? atoi(argv[2]) : 16;         // 每个文件多少个块，用来调整段区的占用率
  int rounds = argc > 3 ? atoi(argv[3]) : 400;    // 随机改写多少次

  // 日志结构：所有写都追加，段内顺序，只有换段才可能跳一次。
  mkfs(path, 4096);
  memset(node, 0, sizeof node);
  memset(segfree, 1, sizeof segfree);
  frontier = SEGBASE;
  cur = -1;                                        // 第一次写先去找一个空闲段
  moved = cleaned = jumps = 0;
  for (int f = 0; f < NF; f++) {
    node[f].size = (uint32_t)fb * BSIZE;
    for (int n = 0; n < fb; n++) lfs_write(f, (uint32_t)n, (uint8_t)('A' + f));
  }
  io.nwrite = 0;
  long j0 = jumps, m0 = moved, c0 = cleaned;
  uint32_t seed = 12345;
  for (int i = 0; i < rounds; i++)
    lfs_write((int)(rnd(&seed) % NF), rnd(&seed) % (uint32_t)fb, 'Z');
  printf("lfs blocks=%d util=%.2f rounds=%d writes=%ld jumps=%ld cleaned=%ld moved=%ld"
         " move_per_seg=%.1f\n", NF * fb, (double)(NF * fb) / (NSEG * SEG), rounds, io.nwrite,
         jumps - j0, cleaned - c0, moved - m0,
         cleaned - c0 ? (double)(moved - m0) / (double)(cleaned - c0) : 0.0);

  // 同一串改写，原地覆盖的版本：写的块数只有一半，可是几乎每一次都落在一个不相邻的位置上。
  mkfs(path, 4096);
  uint8_t buf[BSIZE];
  memset(buf, 'Z', sizeof buf);
  uint32_t home[NF][BSIZE / 4];
  for (int f = 0; f < NF; f++)
    for (int n = 0; n < fb; n++) home[f][n] = (uint32_t)(SEGBASE + f * fb + n);
  io.nwrite = 0;
  seed = 12345;
  long nonseq = 0, prev = -2;
  for (int i = 0; i < rounds; i++) {
    uint32_t b = home[rnd(&seed) % NF][rnd(&seed) % (uint32_t)fb];
    if ((long)b != prev + 1) nonseq++;
    prev = b;
    dwrite(b, buf);
  }
  printf("inplace rounds=%d writes=%ld nonsequential=%ld\n", rounds, io.nwrite, nonseq);
  return 0;
}
