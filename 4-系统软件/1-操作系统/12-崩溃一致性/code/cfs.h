// 各步共用的磁盘布局、块读写与掉电模型。“磁盘”是一个普通文件，块号就是文件里的偏移除以块大小。
// 掉电用 io.budget 模拟：它是这次还允许真正落盘的块写次数，用完之后的每一次 dwrite 都被丢掉。
#ifndef CFS_H
#define CFS_H
#define _GNU_SOURCE
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

enum {
  BSIZE = 512,                 // 一个块的字节数，取一个扇区
  MAXBLOCK = 65536,            // 镜像最多多少块，合 32 MiB
  NDIRECT = 5,                 // 一个 inode 里有多少个直接块指针
  NINDIRECT = BSIZE / 4,       // 一个间接块里装得下多少个块号
  NAMELEN = 28,                // 目录项里的文件名最多多少字节
  NLOG = 32,                   // 日志区的块数，1 块日志头加 31 块日志内容
  MAGIC = 0x43465331,          // 超级块的魔数
  T_FREE = 0, T_FILE = 1, T_DIR = 2,
};

// 超级块放在 0 号块。它比上一小节多出日志区的位置，并留了一个根指针给写时复制那一步。
struct super {
  uint32_t magic, nblock, ninode;
  uint32_t imapstart, bmapstart, inodestart, logstart, datastart;
  uint32_t root, gen;          // 写时复制的根块号与代号，别的步骤不用它们
};

struct dinode {                // 磁盘上的 inode 正好 32 字节，一个块装 16 个
  uint16_t type, nlink;
  uint32_t size;
  uint32_t addr[NDIRECT + 1];  // 前 NDIRECT 个是直接块，最后一个是一级间接块
};

struct dirent { uint32_t inum; char name[NAMELEN]; };

// 块读写与刷盘的次数。budget 为负表示不模拟掉电，否则它是还允许落盘的块写次数。
static struct { long nread, nwrite, nflush, dropped, budget; } io = { 0, 0, 0, 0, -1 };

static int imgfd = -1;
static struct super sb;

static inline void die(const char *what) { perror(what); exit(1); }

static inline void img_open(const char *path, int create) {
  if (imgfd >= 0) close(imgfd);
  imgfd = open(path, O_RDWR | (create ? (O_CREAT | O_TRUNC) : 0), 0644);
  if (imgfd < 0) die(path);
}

static inline void dread(uint32_t b, void *buf) {
  if (pread(imgfd, buf, BSIZE, (off_t)b * BSIZE) != BSIZE) die("pread");
  io.nread++;
}

// 写一个块。掉电之后（budget 用完）这次写就被丢掉，磁盘上留下的仍是旧内容。
static inline void dwrite(uint32_t b, const void *buf) {
  io.nwrite++;
  if (io.budget == 0) { io.dropped++; return; }
  if (io.budget > 0) io.budget--;
  if (pwrite(imgfd, buf, BSIZE, (off_t)b * BSIZE) != BSIZE) die("pwrite");
}

static inline void dflush(void) { io.nflush++; }      // 等前面的写真正落盘，这里只记次数

static inline int bit_get(const uint8_t *m, uint32_t i) { return (m[i / 8] >> (i % 8)) & 1; }
static inline void bit_set(uint8_t *m, uint32_t i) { m[i / 8] |= (uint8_t)(1u << (i % 8)); }
static inline void bit_clr(uint8_t *m, uint32_t i) { m[i / 8] &= (uint8_t)~(1u << (i % 8)); }

// 整张块位图与 inode 位图各读出来放在内存里，各步都按这两份副本分配。
static uint8_t bmap_[MAXBLOCK / 8], imap_[MAXBLOCK / 8];

static inline void bmap_load(void) {
  for (uint32_t i = 0; i < sb.inodestart - sb.bmapstart; i++)
    dread(sb.bmapstart + i, bmap_ + i * BSIZE);
  for (uint32_t i = 0; i < sb.bmapstart - sb.imapstart; i++)
    dread(sb.imapstart + i, imap_ + i * BSIZE);
}

static inline uint32_t bmap_blockof(uint32_t b) { return sb.bmapstart + b / (BSIZE * 8); }

static inline void bmap_store(uint32_t b) { dwrite(bmap_blockof(b), bmap_ + (b / (BSIZE * 8)) * BSIZE); }

static inline uint32_t balloc(void) {                 // 从块位图里取一个空闲块，只改内存里的副本
  for (uint32_t b = sb.datastart; b < sb.nblock; b++)
    if (!bit_get(bmap_, b)) { bit_set(bmap_, b); return b; }
  return 0;
}

static inline uint32_t inode_blockof(uint32_t inum) { return sb.inodestart + inum / (BSIZE / 32); }

static inline void iread(uint32_t inum, struct dinode *d) {
  struct dinode blk[BSIZE / 32];
  dread(inode_blockof(inum), blk);
  *d = blk[inum % (BSIZE / 32)];
}

static inline void iwrite(uint32_t inum, const struct dinode *d) {
  struct dinode blk[BSIZE / 32];
  dread(inode_blockof(inum), blk);
  blk[inum % (BSIZE / 32)] = *d;
  dwrite(inode_blockof(inum), blk);
}

static inline uint32_t ialloc(uint16_t type) {
  for (uint32_t i = 1; i < sb.ninode; i++)
    if (!bit_get(imap_, i)) {
      bit_set(imap_, i);
      dwrite(sb.imapstart + i / (BSIZE * 8), imap_ + (i / (BSIZE * 8)) * BSIZE);
      struct dinode d = { type, 1, 0, { 0 } };
      iwrite(i, &d);
      return i;
    }
  return 0;
}

// 格式化：按块数算出各段的长度，写进超级块，再把元数据各块标成已占用。
static inline void mkfs(const char *path, uint32_t nblock) {
  uint8_t zero[BSIZE] = { 0 };
  img_open(path, 1);
  if (ftruncate(imgfd, (off_t)nblock * BSIZE) < 0) die("ftruncate");
  uint32_t ninode = nblock / 32;
  sb = (struct super){ MAGIC, nblock, ninode, 1, 0, 0, 0, 0, 0, 0 };
  sb.bmapstart = sb.imapstart + (ninode + BSIZE * 8 - 1) / (BSIZE * 8);
  sb.inodestart = sb.bmapstart + (nblock + BSIZE * 8 - 1) / (BSIZE * 8);
  sb.logstart = sb.inodestart + (ninode * 32 + BSIZE - 1) / BSIZE;
  sb.datastart = sb.logstart + NLOG;
  for (uint32_t b = 1; b < sb.datastart; b++) dwrite(b, zero);
  memset(bmap_, 0, sizeof bmap_);
  memset(imap_, 0, sizeof imap_);
  for (uint32_t b = 0; b < sb.datastart; b++) bit_set(bmap_, b);
  bit_set(imap_, 0);
  for (uint32_t i = 0; i * BSIZE * 8 < nblock; i++) dwrite(sb.bmapstart + i, bmap_ + i * BSIZE);
  dwrite(sb.imapstart, imap_);
  uint8_t sbuf[BSIZE] = { 0 };
  memcpy(sbuf, &sb, sizeof sb);
  dwrite(0, sbuf);
}

static inline void mount_(const char *path) {
  uint8_t sbuf[BSIZE];
  img_open(path, 0);
  dread(0, sbuf);
  memcpy(&sb, sbuf, sizeof sb);
  if (sb.magic != MAGIC) { fprintf(stderr, "bad magic\n"); exit(1); }
  bmap_load();
}

// 取文件第 n 个块的块号，alloc 为真时顺带分配。只改内存里的位图副本，谁写回由各步自己决定。
static inline uint32_t bmap_of(struct dinode *d, uint32_t n, int alloc, uint32_t *idx) {
  if (idx) *idx = 0;
  if (n < NDIRECT) {
    if (!d->addr[n] && alloc) d->addr[n] = balloc();
    return d->addr[n];
  }
  if (n >= NDIRECT + NINDIRECT) return 0;
  if (!d->addr[NDIRECT]) {
    if (!alloc) return 0;
    d->addr[NDIRECT] = balloc();
  }
  if (idx) *idx = d->addr[NDIRECT];
  uint32_t tab[NINDIRECT];
  dread(d->addr[NDIRECT], tab);
  if (!tab[n - NDIRECT] && alloc) {
    tab[n - NDIRECT] = balloc();
    dwrite(d->addr[NDIRECT], tab);
  }
  return tab[n - NDIRECT];
}

// 在目录 dp 里添一条目录项。目录的内容就是一串定长的目录项，布局与上一小节相同。
static inline void dirlink(uint32_t dp, const char *name, uint32_t inum) {
  struct dinode d;
  struct dirent blk[BSIZE / sizeof(struct dirent)];
  iread(dp, &d);
  for (uint32_t off = 0; off < d.size; off += BSIZE) {
    uint32_t b = bmap_of(&d, off / BSIZE, 0, 0);
    dread(b, blk);
    for (size_t i = 0; i < BSIZE / sizeof(struct dirent); i++)
      if (!blk[i].inum) {
        blk[i].inum = inum;
        snprintf(blk[i].name, NAMELEN, "%s", name);
        dwrite(b, blk);
        return;
      }
  }
  uint32_t b = bmap_of(&d, d.size / BSIZE, 1, 0);
  bmap_store(b);
  memset(blk, 0, sizeof blk);
  blk[0].inum = inum;
  snprintf(blk[0].name, NAMELEN, "%s", name);
  dwrite(b, blk);
  d.size += BSIZE;
  iwrite(dp, &d);
}

// 往文件后面追加 n 个块，每个块填上一个可以认出来的字节。这是各步共用的“一次操作”。
static inline void fappend(uint32_t inum, uint32_t n, uint8_t fill) {
  struct dinode d;
  uint8_t buf[BSIZE];
  iread(inum, &d);
  for (uint32_t k = 0; k < n; k++) {
    uint32_t b = bmap_of(&d, d.size / BSIZE, 1, 0);
    if (!b) break;
    memset(buf, fill, sizeof buf);
    dwrite(b, buf);
    bmap_store(b);
    d.size += BSIZE;
    iwrite(inum, &d);
  }
}

// 建一个空的根目录，再在它下面建若干个文件，每个文件 nblk 个块。各步用它铺出一个有内容的镜像。
static inline uint32_t mkroot(void) {
  uint32_t r = ialloc(T_DIR);
  struct dinode d;
  iread(r, &d);
  d.nlink = 1;
  iwrite(r, &d);
  return r;
}

#endif
