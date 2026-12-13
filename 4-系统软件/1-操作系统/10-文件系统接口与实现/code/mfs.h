// 各步共用的磁盘布局与块读写。所谓“磁盘”是一个普通文件，块号就是文件里的偏移除以块大小。
#ifndef MFS_H
#define MFS_H
#define _GNU_SOURCE
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

enum {
  BSIZE = 512,                 // 一个块的字节数，取一个扇区
  NBLOCK = 4096,               // 整个镜像一共多少块，合 2 MiB
  NINODE = 128,                // inode 表里有多少个 inode
  NDIRECT = 5,                 // 一个 inode 里有多少个直接块指针
  NINDIRECT = BSIZE / 4,       // 一个间接块里装得下多少个块号
  NAMELEN = 28,                // 目录项里的文件名最多多少字节
  MAGIC = 0x4D465331,          // 超级块的魔数，挂载时用它认出自己的格式
  T_FREE = 0, T_FILE = 1, T_DIR = 2, T_SYM = 3,
};

// 超级块放在 0 号块，记下各段的位置与大小，是整个磁盘数据结构的根。
struct super {
  uint32_t magic, nblock, ninode;
  uint32_t imapstart, bmapstart, inodestart, datastart;
};

// 磁盘上的 inode 正好 32 字节，一个块装 16 个。它只记文件本身的属性，不记名字。
struct dinode {
  uint16_t type;               // 空闲、普通文件、目录还是符号链接
  uint16_t nlink;              // 有多少个目录项指向这个 inode
  uint32_t size;               // 文件的字节数
  uint32_t addr[NDIRECT + 1];  // 前 NDIRECT 个是直接块，最后一个是一级间接块
};

// 目录项也是 32 字节，一个块装 16 个。目录的内容就是一串这样的项。
struct dirent {
  uint32_t inum;
  char name[NAMELEN];
};

// 块读写的次数，各步都用它来报告“碰了几次磁盘”。
struct iostat { long nread, nwrite; };
static struct iostat io;

static int imgfd = -1;

static inline void die(const char *what) {
  perror(what);
  exit(1);
}

static inline void img_open(const char *path, int create) {
  imgfd = open(path, O_RDWR | (create ? (O_CREAT | O_TRUNC) : 0), 0644);
  if (imgfd < 0) die(path);
  if (create && ftruncate(imgfd, (off_t)NBLOCK * BSIZE) < 0) die("ftruncate");
}

static inline void dread(uint32_t b, void *buf) {      // 从“磁盘”读一个块
  if (pread(imgfd, buf, BSIZE, (off_t)b * BSIZE) != BSIZE) die("pread");
  io.nread++;
}

static inline void dwrite(uint32_t b, const void *buf) {   // 往“磁盘”写一个块
  if (pwrite(imgfd, buf, BSIZE, (off_t)b * BSIZE) != BSIZE) die("pwrite");
  io.nwrite++;
}

// 位图里的一位对应一个块或者一个 inode，置位表示已占用。
static inline int bit_get(const uint8_t *m, uint32_t i) { return (m[i / 8] >> (i % 8)) & 1; }
static inline void bit_set(uint8_t *m, uint32_t i) { m[i / 8] |= (uint8_t)(1u << (i % 8)); }
static inline void bit_clr(uint8_t *m, uint32_t i) { m[i / 8] &= (uint8_t)~(1u << (i % 8)); }

#endif
