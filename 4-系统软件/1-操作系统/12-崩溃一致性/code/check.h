// 事后检查器：遍历整个镜像，核对块位图与 inode 引用是否一致、链接数是否等于真实的目录项数、
// 块号是否越界。repair 为真时顺手修，修不了的只报出来。第 1 步起的各步都用它判断结构是否一致。
#ifndef CHECK_H
#define CHECK_H
#include "cfs.h"

struct report {
  int leak;        // 位图标成占用，却没有任何 inode 引用它
  int dangling;    // 被 inode 引用，位图却标成空闲
  int shared;      // 同一个块被两个以上 inode 引用
  int oob;         // 块号落在数据区之外
  int nlink_bad;   // inode 的链接数与指向它的目录项数不符
  int fixed;       // 这次修好了几处
  long reads;      // 检查一共读了多少个块
};

static int refcnt[MAXBLOCK];     // 每个块被多少个 inode 引用
static int linkcnt[MAXBLOCK];    // 每个 inode 被多少条目录项指向
static uint16_t nlinkof[MAXBLOCK];

static inline struct report fsck(int repair) {
  struct report r = { 0, 0, 0, 0, 0, 0, 0 };
  long reads0 = io.nread;
  uint8_t sbuf[BSIZE];
  dread(0, sbuf);
  memcpy(&sb, sbuf, sizeof sb);
  bmap_load();                                   // 两张位图整个读进来
  memset(refcnt, 0, sizeof(int) * sb.nblock);
  memset(linkcnt, 0, sizeof(int) * sb.ninode);

  // 第一遍：整张 inode 表逐块读过去，从每个在用的 inode 出发数清每个块被引用了几次，
  // 目录还要把它的内容块读出来，数清每个 inode 号被多少条目录项指向。
  for (uint32_t i = 1; i < sb.ninode; i++) {
    static struct dinode blk[BSIZE / 32];
    if (i % (BSIZE / 32) == 0 || i == 1) dread(inode_blockof(i), blk);
    struct dinode d = blk[i % (BSIZE / 32)];
    nlinkof[i] = d.nlink;
    if (d.type == T_FREE) continue;
    uint32_t nb = (d.size + BSIZE - 1) / BSIZE;
    for (uint32_t n = 0; n < nb; n++) {
      uint32_t b;
      if (n < NDIRECT) b = d.addr[n];
      else {
        if (!d.addr[NDIRECT]) continue;
        uint32_t tab[NINDIRECT];
        dread(d.addr[NDIRECT], tab);
        b = tab[n - NDIRECT];
      }
      if (!b) continue;
      if (b < sb.datastart || b >= sb.nblock) { r.oob++; continue; }
      refcnt[b]++;
    }
    if (d.addr[NDIRECT]) refcnt[d.addr[NDIRECT]]++;
    if (d.type != T_DIR) continue;
    for (uint32_t off = 0; off < d.size && off / BSIZE < NDIRECT; off += BSIZE) {
      uint32_t b = d.addr[off / BSIZE];
      if (!b || b >= sb.nblock) continue;
      struct dirent de[BSIZE / sizeof(struct dirent)];
      dread(b, de);
      for (size_t k = 0; k < BSIZE / sizeof(struct dirent); k++)
        if (de[k].inum && de[k].inum < sb.ninode) linkcnt[de[k].inum]++;
    }
  }

  // 第二遍：把引用计数与块位图逐位对照。两个方向的不一致各有各的后果。
  for (uint32_t b = sb.datastart; b < sb.nblock; b++) {
    if (refcnt[b] > 1) r.shared++;                 // 两个 inode 指向同一个块，谁对无从判断
    if (refcnt[b] && !bit_get(bmap_, b)) {
      r.dangling++;
      if (repair) { bit_set(bmap_, b); bmap_store(b); r.fixed++; }
    }
    if (!refcnt[b] && bit_get(bmap_, b)) {
      r.leak++;
      if (repair) { bit_clr(bmap_, b); bmap_store(b); r.fixed++; }
    }
  }

  // 第三遍：链接数必须等于真实的目录项数，这一条检查器总能算出正确答案。
  for (uint32_t i = 2; i < sb.ninode; i++) {
    if (!nlinkof[i]) continue;
    if ((int)nlinkof[i] != linkcnt[i]) {
      r.nlink_bad++;
      if (repair) {
        struct dinode d;
        iread(i, &d);
        d.nlink = (uint16_t)linkcnt[i];
        iwrite(i, &d);
        r.fixed++;
      }
    }
  }
  r.reads = io.nread - reads0;
  return r;
}

static inline int consistent(const struct report *r) {
  return !r->leak && !r->dangling && !r->shared && !r->oob && !r->nlink_bad;
}

#endif
