// 第 4 步：块怎么分配。同一串操作分别交给连续分配、链式分配和索引分配，
// 量出各自的搬家次数、碎片、随机访问代价，以及小文件多时元数据占掉多少空间。
// 用法：f4 <镜像文件> <文件数> <每个文件的块数>
#include "mfs.h"

enum { MAXF = 256, MAXG = 64 };

static struct super sb;
static uint8_t bmap_[BSIZE];              // 块位图的一份内存副本，这一步只做分配不写数据

static void fmt(void) {
  sb.magic = MAGIC;
  sb.nblock = NBLOCK;
  sb.ninode = NINODE;
  sb.imapstart = 1;
  sb.bmapstart = 2;
  sb.inodestart = 3;
  sb.datastart = sb.inodestart + NINODE * sizeof(struct dinode) / BSIZE;
  memset(bmap_, 0, sizeof bmap_);
  for (uint32_t b = 0; b < sb.datastart; b++) bit_set(bmap_, b);
}

static uint32_t alloc_one(void) {
  for (uint32_t b = sb.datastart; b < sb.nblock; b++)
    if (!bit_get(bmap_, b)) { bit_set(bmap_, b); return b; }
  return 0;
}

// 首次适配地找一段连续的空闲块，连续分配要靠它。
static uint32_t alloc_run(uint32_t n) {
  uint32_t run = 0;
  for (uint32_t b = sb.datastart; b < sb.nblock; b++) {
    run = bit_get(bmap_, b) ? 0 : run + 1;
    if (run == n) {
      for (uint32_t i = b + 1 - n; i <= b; i++) bit_set(bmap_, i);
      return b + 1 - n;
    }
  }
  return 0;
}

static void free_run(uint32_t start, uint32_t n) {
  for (uint32_t i = 0; i < n; i++) bit_clr(bmap_, start + i);
}

static uint32_t free_blocks(void) {
  uint32_t n = 0;
  for (uint32_t b = sb.datastart; b < sb.nblock; b++) n += !bit_get(bmap_, b);
  return n;
}

// 最大的一段连续空闲块。它比空闲总量小得多，就是外部碎片的度量。
static uint32_t largest_run(void) {
  uint32_t run = 0, best = 0;
  for (uint32_t b = sb.datastart; b < sb.nblock; b++) {
    run = bit_get(bmap_, b) ? 0 : run + 1;
    if (run > best) best = run;
  }
  return best;
}

int main(int argc, char **argv) {
  const char *path = argc > 1 ? argv[1] : "fs.img";
  int nf = argc > 2 ? atoi(argv[2]) : 64;
  int ng = argc > 3 ? atoi(argv[3]) : 20;
  if (nf > MAXF) nf = MAXF;
  if (ng > MAXG) ng = MAXG;
  img_open(path, 1);
  close(imgfd);

  // 连续分配：每个文件必须占一段连续的块，交错追加时一次次被迫整体搬家。
  fmt();
  uint32_t start[MAXF] = { 0 }, len[MAXF] = { 0 };
  long moves = 0, copied = 0;
  int failed = 0;
  for (int g = 0; g < ng; g++)
    for (int f = 0; f < nf; f++) {
      if (len[f] == 0) {
        start[f] = alloc_run(1);
        len[f] = start[f] ? 1 : 0;
        if (!start[f]) failed++;
        continue;
      }
      uint32_t next = start[f] + len[f];
      if (next < sb.nblock && !bit_get(bmap_, next)) {     // 紧挨着还空着，直接接上
        bit_set(bmap_, next);
        len[f]++;
        continue;
      }
      uint32_t ns = alloc_run(len[f] + 1);                 // 否则另找一段，把旧内容搬过去
      if (!ns) { failed++; continue; }
      moves++;
      copied += len[f];
      free_run(start[f], len[f]);
      start[f] = ns;
      len[f]++;
    }
  printf("contiguous files=%d blocks=%d moves=%ld copied=%ld failed=%d frag_per_file=0\n", nf,
         ng, moves, copied, failed);

  // 链式与索引分配都不要求连续，分到的块序列一样，差别在于怎样找到第 k 块。
  fmt();
  uint32_t blk[MAXF][MAXG];
  for (int g = 0; g < ng; g++)
    for (int f = 0; f < nf; f++) blk[f][g] = alloc_one();
  long runs = 0;
  for (int f = 0; f < nf; f++) {
    runs++;
    for (int g = 1; g < ng; g++)
      if (blk[f][g] != blk[f][g - 1] + 1) runs++;
  }
  double per_file = (double)runs / nf;
  long linked_reads = (long)nf * ng;                       // 链式要从头走到第 k 块
  long indexed_reads = 2 * (long)nf;                       // 索引只要读一个索引块再读数据块
  uint32_t index_blocks = 0;
  for (int f = 0; f < nf; f++)
    if (ng > (int)NDIRECT) index_blocks++;                 // 超过直接块个数才需要一个间接块
  printf("linked files=%d blocks=%d frag_per_file=%.1f seeks_per_file=%.1f"
         " last_block_reads=%ld payload_per_block=%zu\n",
         nf, ng, per_file, per_file - 1, linked_reads, BSIZE - sizeof(uint32_t));
  printf("indexed files=%d blocks=%d frag_per_file=%.1f last_block_reads=%ld index_blocks=%u"
         " index_pct=%.2f\n",
         nf, ng, per_file, indexed_reads, index_blocks,
         100.0 * index_blocks / ((double)nf * ng + index_blocks));

  // 删掉一半文件之后，空闲总量还有很多，最大的一段连续空闲却只剩一点点。
  for (int f = 0; f < nf; f += 2)
    for (int g = 0; g < ng; g++) bit_clr(bmap_, blk[f][g]);
  uint32_t freed = free_blocks(), big = largest_run(), fits = 0;
  while (alloc_run((uint32_t)ng)) fits++;        // 还放得下几个连续的 ng 块文件
  printf("fragment free=%u largest_run=%u need=%d fits_contiguous=%u fits_indexed=%u\n", freed,
         big, ng, fits, freed / (uint32_t)ng);

  // 小文件多的时候，一个 inode 加两张位图里的两位，摊到一个 512 字节的文件上是多少。
  double meta = (double)sizeof(struct dinode) + 2.0 / 8.0;
  printf("overhead dinode=%zu per_small_file_bytes=%.2f pct_of_one_block=%.2f"
         " pct_of_%d_blocks=%.2f\n",
         sizeof(struct dinode), meta, 100.0 * meta / BSIZE, ng,
         100.0 * (meta + (ng > (int)NDIRECT ? BSIZE : 0)) / ((double)ng * BSIZE));
  return 0;
}
