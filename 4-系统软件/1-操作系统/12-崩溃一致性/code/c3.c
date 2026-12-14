// 第 3 步：日志把每个块写两遍，代价有多大。同一串操作在无日志、全日志、只记元数据三种模式下
// 各写了多少个块、刷了几次盘；只记元数据省下来的那一半，换回来的是什么风险。
#include "check.h"
#include "log.h"

enum { NFILE = 24, NPER = NDIRECT };     // 24 个文件，每个文件一次追加 5 个块，正好填满直接块

static void prepare(const char *path, uint32_t *inum) {
  mkfs(path, 4096);
  uint32_t root = mkroot();
  for (int i = 0; i < NFILE; i++) {      // 文件先建好，这一步只量“往文件里追加”的代价
    char name[NAMELEN];
    snprintf(name, sizeof name, "f%d", i);
    inum[i] = ialloc(T_FILE);
    dirlink(root, name, inum[i]);
  }
  mount_(path);
}

// 一次追加 NPER 个块。mode 决定这几处改动走哪条路：
// 'n' 直接落到各自的位置；'j' 全部进日志；'m' 数据先落位再把元数据进日志；'w' 元数据先提交。
static void append_mode(uint32_t inum, char mode) {
  struct dinode d, ib[BSIZE / 32];
  uint8_t buf[BSIZE];
  uint32_t blk[NPER];
  iread(inum, &d);
  for (int k = 0; k < NPER; k++) blk[k] = bmap_of(&d, d.size / BSIZE + k, 1, 0);
  d.size += NPER * BSIZE;
  dread(inode_blockof(inum), ib);
  ib[inum % (BSIZE / 32)] = d;
  memset(buf, 'D', sizeof buf);
  if (mode == 'n') {                     // 无日志：数据、位图、inode 各写各的，次序听天由命
    for (int k = 0; k < NPER; k++) dwrite(blk[k], buf);
    bmap_store(blk[0]);
    dwrite(inode_blockof(inum), ib);
    dflush();
    return;
  }
  if (mode == 'm' || mode == 'w') {      // 只记元数据：数据块一辈子只写一遍，直接写到它的位置上
    if (mode == 'm') {
      for (int k = 0; k < NPER; k++) dwrite(blk[k], buf);
      dflush();                          // 有序模式：等数据落盘，再提交指向它的元数据
    }
    log_begin();
    log_write(bmap_blockof(blk[0]), bmap_ + (blk[0] / (BSIZE * 8)) * BSIZE);
    log_write(inode_blockof(inum), ib);
    log_commit(1);
    if (mode == 'w') for (int k = 0; k < NPER; k++) dwrite(blk[k], buf);
    return;
  }
  log_begin();                           // 全日志：数据块也进日志，于是每个块都写两遍
  for (int k = 0; k < NPER; k++) log_write(blk[k], buf);
  log_write(bmap_blockof(blk[0]), bmap_ + (blk[0] / (BSIZE * 8)) * BSIZE);
  log_write(inode_blockof(inum), ib);
  log_commit(1);
}

int main(int argc, char **argv) {
  const char *path = argc > 1 ? argv[1] : "c3.img";
  uint32_t inum[NFILE];
  long base = 0;

  for (const char *m = "njm"; *m; m++) {
    prepare(path, inum);
    io.nwrite = io.nflush = 0;
    for (int i = 0; i < NFILE; i++) append_mode(inum[i], *m);
    long w = io.nwrite, fl = io.nflush;
    long payload = (long)NFILE * NPER;
    if (*m == 'n') base = w;
    struct report r = fsck(0);
    printf("mode=%c writes=%ld flushes=%ld payload=%ld amp=%.2f vs_nolog=%.2f after=%s\n",
           *m, w, fl, payload, (double)w / payload, (double)w / base,
           consistent(&r) ? "clean" : "dirty");
  }

  // 只记元数据换来的风险：元数据先提交、数据还没落到它的位置上时掉电。
  for (const char *m = "wm"; *m; m++) {
    prepare(path, inum);
    uint32_t old = ialloc(T_FILE);                 // 一个马上要被删掉的文件，内容是别人的秘密
    dirlink(1, "old", old);
    struct dinode d;
    uint8_t buf[BSIZE];
    iread(old, &d);
    uint32_t secret = bmap_of(&d, 0, 1, 0);
    memset(buf, 0, sizeof buf);
    memcpy(buf, "SECRET", 6);
    dwrite(secret, buf);
    d.size = BSIZE;
    iwrite(old, &d);
    bmap_store(secret);
    d.type = T_FREE;                               // 删掉它：inode 置空、位图上的那一位清掉
    d.size = 0;
    iwrite(old, &d);
    bit_clr(bmap_, secret);
    bmap_store(secret);
    mount_(path);

    io.budget = *m == 'w' ? 5 : 5 + NPER;          // 恰好停在元数据已提交、数据还没落位的那一刻
    append_mode(inum[0], *m);
    io.budget = -1;
    mount_(path);
    log_recover();
    iread(inum[0], &d);
    struct report r = fsck(0);
    int reused = 0;
    for (int k = 0; k < NDIRECT; k++) reused |= d.addr[k] == secret;
    dread(secret, buf);
    printf("risk mode=%c reused=%d size=%u reads=%.6s check=%s\n", *m, reused, d.size,
           buf[0] ? (char *)buf : "zero", consistent(&r) ? "clean" : "dirty");
  }
  return 0;
}
