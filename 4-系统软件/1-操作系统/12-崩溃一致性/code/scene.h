// 第 0 步的崩溃现场：一次“给文件追加一个块”要改数据块、块位图、inode 三处，
// 用一个三位的掩码决定哪几处真的落了盘，就得到八种崩溃现场。第 1、2 步都拿它们来试。
#ifndef SCENE_H
#define SCENE_H
#include "cfs.h"

static inline uint32_t setup(const char *path) {   // 铺一个干净的镜像，里面有一个两块大的文件 /f
  mkfs(path, 4096);
  uint32_t r = mkroot();
  uint32_t f = ialloc(T_FILE);
  dirlink(r, "f", f);
  fappend(f, 2, 'A');
  return f;
}

// 第 0 位是数据块，第 1 位是块位图，第 2 位是 inode；置位表示这一处的写落了盘。
static inline uint32_t append_masked(uint32_t inum, int mask) {
  struct dinode d;
  uint8_t buf[BSIZE];
  iread(inum, &d);
  uint32_t b = bmap_of(&d, d.size / BSIZE, 1, 0);   // 挑一个空闲块，只改内存里的位图副本
  memset(buf, 'B', sizeof buf);
  if (mask & 1) dwrite(b, buf);                     // 把用户的数据写进这个块
  if (mask & 2) bmap_store(b);                      // 把位图里这一位置成已占用
  if (mask & 4) { d.size += BSIZE; iwrite(inum, &d); }   // 让 inode 指向它并加大文件长度
  return b;
}

#endif
