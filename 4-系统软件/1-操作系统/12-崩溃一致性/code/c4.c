// 第 4 步：永不原地覆盖。改一个块就另写一份新的，再自底向上重写指针链，最后用一次原子的根指针
// 切换让新旧两棵树整体换代。崩溃发生在切换之前还是之后，看到的都只会是两个一致状态之一。
#include "cfs.h"

enum { NFILES = 4, FBLOCKS = 64 };        // 四个文件，每个 64 个数据块

// 根块里放分配的边界和各文件的 inode 块号；一个 inode 独占一个块，里面只有长度和间接块号。
struct croot { uint32_t frontier, ino[NFILES], pad[BSIZE / 4 - 1 - NFILES]; };
struct cnode { uint32_t size, ind, pad[BSIZE / 4 - 2]; };

static void sb_store(void) {              // 切换根指针的那一次写：一个扇区，要么发生要么没有
  uint8_t sbuf[BSIZE] = { 0 };
  memcpy(sbuf, &sb, sizeof sb);
  dwrite(0, sbuf);
}

static void cow_mkfs(const char *path) {
  struct croot r;
  struct cnode nd;
  uint32_t ind[NINDIRECT];
  uint8_t buf[BSIZE];
  mkfs(path, 4096);
  r.frontier = sb.datastart;
  for (int f = 0; f < NFILES; f++) {
    memset(buf, 'A' + f, sizeof buf);
    for (int n = 0; n < FBLOCKS; n++) { ind[n] = r.frontier++; dwrite(ind[n], buf); }
    nd.size = FBLOCKS * BSIZE;
    nd.ind = r.frontier++;
    dwrite(nd.ind, ind);
    r.ino[f] = r.frontier++;
    dwrite(r.ino[f], &nd);
  }
  sb.root = r.frontier++;
  dwrite(sb.root, &r);
  sb.gen = 1;
  sb_store();
}

// 改写文件 f 的第 n 个数据块：数据、间接块、inode 块、根块各另写一份，最后切换根指针。
static void cow_write(int f, uint32_t n, uint8_t fill) {
  struct croot r;
  struct cnode nd;
  uint32_t ind[NINDIRECT];
  uint8_t buf[BSIZE];
  dread(sb.root, &r);
  dread(r.ino[f], &nd);
  dread(nd.ind, ind);
  memset(buf, fill, sizeof buf);
  uint32_t nb = r.frontier++;
  dwrite(nb, buf);                        // 一、新的数据块，旧的那个一个字节也没动
  ind[n] = nb;
  uint32_t ni = r.frontier++;
  dwrite(ni, ind);                        // 二、新的间接块，除了这一项其余都指向共享的旧块
  nd.ind = ni;
  uint32_t nn = r.frontier++;
  dwrite(nn, &nd);                        // 三、新的 inode 块
  r.ino[f] = nn;
  uint32_t nr = r.frontier++;
  dwrite(nr, &r);                         // 四、新的根块
  sb.root = nr;
  sb.gen++;
  sb_store();                             // 五、一次扇区写，新旧两棵树整体换代
}

static uint8_t cow_read(uint32_t root, int f, uint32_t n) {
  struct croot r;
  struct cnode nd;
  uint32_t ind[NINDIRECT];
  uint8_t buf[BSIZE];
  dread(root, &r);
  dread(r.ino[f], &nd);
  dread(nd.ind, ind);
  dread(ind[n], buf);
  return buf[0];
}

static void remount(const char *path) {
  uint8_t sbuf[BSIZE];
  img_open(path, 0);
  dread(0, sbuf);
  memcpy(&sb, sbuf, sizeof sb);
}

int main(int argc, char **argv) {
  const char *path = argc > 1 ? argv[1] : "c4.img";

  cow_mkfs(path);
  io.nwrite = 0;
  cow_write(0, 7, 'Z');
  printf("update writes=%ld depth=4 levels=data,indirect,inode,root\n", io.nwrite);

  // 在每一个写入点掉电，看文件系统落到哪个状态。只有两种，没有中间状态。
  int old_ = 0, new_ = 0, other = 0;
  for (long k = 0; k <= 5; k++) {
    cow_mkfs(path);
    io.budget = k;
    cow_write(0, 7, 'Z');
    io.budget = -1;
    remount(path);
    uint8_t v = cow_read(sb.root, 0, 7);
    if (v == 'A') old_++; else if (v == 'Z') new_++; else other++;
  }
  printf("crash points=6 old=%d new=%d mixed=%d gen_after=%u\n", old_, new_, other, sb.gen);

  // 旧的根块还在，于是旧的那一代整棵树都还读得到——快照就是留着一个旧根不放。
  cow_mkfs(path);
  uint32_t snap = sb.root;
  for (int i = 0; i < 5; i++) cow_write(0, (uint32_t)i, 'Z');
  remount(path);
  printf("snapshot old=%c new=%c gen=%u\n", cow_read(snap, 0, 0), cow_read(sb.root, 0, 0),
         sb.gen);

  // 代价：每改一个块就新占指针链上的四个块，而文件本身的其余块原封不动地被两代共享。
  cow_mkfs(path);
  struct croot r;
  dread(sb.root, &r);
  uint32_t before = r.frontier;
  struct cnode nd0;
  uint32_t ind0[NINDIRECT];
  dread(r.ino[0], &nd0);
  dread(nd0.ind, ind0);
  int seq0 = 0;
  for (int n = 1; n < FBLOCKS; n++) if (ind0[n] == ind0[n - 1] + 1) seq0++;
  for (int i = 0; i < 20; i++) cow_write(0, (uint32_t)(i * 3 % FBLOCKS), 'Z');
  remount(path);
  dread(sb.root, &r);
  struct cnode nd;
  uint32_t ind[NINDIRECT];
  dread(r.ino[0], &nd);
  dread(nd.ind, ind);
  int seq = 0;
  for (int n = 1; n < FBLOCKS; n++) if (ind[n] == ind[n - 1] + 1) seq++;
  printf("cost updates=20 payload=20 newblocks=%u amp=%.2f adjacent_before=%d adjacent_after=%d"
         " pairs=%d\n", r.frontier - before, (double)(r.frontier - before) / 20, seq0, seq,
         FBLOCKS - 1);
  return 0;
}
