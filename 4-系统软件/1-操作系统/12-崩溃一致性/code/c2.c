// 第 2 步：先把要做的事写下来。一次操作要改的几处先成组写进日志区，写一条提交记录，然后才改
// 真正的位置，最后释放日志。关键是提交记录必须在日志内容全部落盘之后才写。
#include "check.h"
#include "log.h"
#include "scene.h"

// 把“追加一个块”写成一个事务：三处改动先进日志，提交之后才落到各自的位置上。
static void append_logged(uint32_t inum, uint8_t fill, int order) {
  struct dinode d, ib[BSIZE / 32];
  uint8_t buf[BSIZE];
  iread(inum, &d);
  uint32_t b = bmap_of(&d, d.size / BSIZE, 1, 0);
  memset(buf, fill, sizeof buf);
  dread(inode_blockof(inum), ib);
  d.size += BSIZE;
  ib[inum % (BSIZE / 32)] = d;
  log_begin();
  log_write(b, buf);                                     // 数据块
  log_write(bmap_blockof(b), bmap_ + (b / (BSIZE * 8)) * BSIZE);   // 块位图
  log_write(inode_blockof(inum), ib);                    // inode 所在的块
  log_commit(order);
}

// 在第 budget 次块写之后掉电，重启、恢复、检查，并看崩溃前就在的那个文件还在不在。
static int try_crash(const char *path, int order, long budget, int *grew, int *intact) {
  uint32_t f = setup(path);
  mount_(path);
  io.budget = budget;
  append_logged(f, 'B', order);
  io.budget = -1;
  mount_(path);
  log_recover();
  struct dinode d;
  uint8_t buf[BSIZE];
  iread(f, &d);
  *grew = d.size / BSIZE > 2;
  *intact = 0;
  if (d.type == T_FILE && d.size >= 2 * BSIZE && d.addr[0]) {
    dread(d.addr[0], buf);
    *intact = buf[0] == 'A';
  }
  struct report r = fsck(0);
  return consistent(&r);
}

int main(int argc, char **argv) {
  const char *path = argc > 1 ? argv[1] : "c2.img";
  int grew = 0, intact = 0;

  uint32_t f = setup(path);                              // 先数一数一个事务一共写几个块
  mount_(path);
  io.nwrite = 0;
  append_logged(f, 'B', 1);
  long total = io.nwrite, flushes = io.nflush;
  printf("txn logged=3 writes=%ld flushes=%ld\n", total, flushes);

  for (int order = 1; order >= 0; order--) {             // 正确的次序，再把提交记录提前
    int good = 0, bad = 0, done = 0, lost = 0;
    for (long k = 0; k <= total; k++) {
      if (try_crash(path, order, k, &grew, &intact)) good++; else bad++;
      done += grew;
      lost += !intact;
    }
    printf("%s points=%ld consistent=%d broken=%d applied=%d lost=%d\n",
           order ? "wal" : "commit-first", total + 1, good, bad, done, lost);
  }

  // 恢复的代价与日志大小成正比，检查的代价与磁盘大小成正比。在同一个 32 MiB 的镜像上比一比。
  mkfs(path, 65536);
  uint32_t root = mkroot();
  for (int i = 0; i < 40; i++) {
    char name[NAMELEN];
    snprintf(name, sizeof name, "f%d", i);
    uint32_t fi = ialloc(T_FILE);
    dirlink(root, name, fi);
    fappend(fi, 3, 'A');
  }
  mount_(path);
  io.budget = 5;                                         // 在装入的半道上掉电
  append_logged(2, 'B', 1);
  io.budget = -1;
  mount_(path);
  io.nread = 0;
  uint32_t n = log_recover();
  long rec = io.nread;
  io.nread = 0;
  struct report r = fsck(0);
  printf("compare nblock=65536 replayed=%u recover_reads=%ld check_reads=%ld after=%s\n",
         n, rec, r.reads, consistent(&r) ? "clean" : "dirty");
  return 0;
}
