// 第 1 步：事后检查与修复。把第 0 步的八种崩溃现场逐个交给检查器，看它能发现什么、能修什么，
// 又在哪一种情形下只能二选一；再量出检查一个镜像要读多少个块。
#include "check.h"
#include "scene.h"

int main(int argc, char **argv) {
  const char *path = argc > 1 ? argv[1] : "c1.img";

  for (int mask = 0; mask < 8; mask++) {
    uint32_t f = setup(path);
    append_masked(f, mask);
    mount_(path);
    struct report r = fsck(0);                   // 先只检查，不修
    struct report fix = fsck(1);                 // 再修一遍
    struct report again = fsck(0);               // 修完再查，看是否已经一致
    printf("scene=%d%d%d leak=%d dangling=%d shared=%d nlink_bad=%d fixed=%d after=%s\n",
           (mask >> 2) & 1, (mask >> 1) & 1, mask & 1, r.leak, r.dangling, r.shared,
           r.nlink_bad, fix.fixed, consistent(&again) ? "clean" : "dirty");
  }

  // 一个块被两个 inode 引用：检查器看得见，却没有办法知道哪一个才是对的。
  uint32_t f = setup(path);
  uint32_t b = append_masked(f, 5);              // 数据与 inode 落了盘，位图没有
  mount_(path);
  uint32_t g = ialloc(T_FILE);
  dirlink(1, "g", g);
  fappend(g, 1, 'C');
  struct report r = fsck(0);
  struct report fix = fsck(1);
  struct report again = fsck(0);
  printf("double block=%u shared=%d fixed=%d shared_after=%d after=%s\n",
         b, r.shared, fix.fixed, again.shared, consistent(&again) ? "clean" : "dirty");

  // 链接数对不上：这一条检查器总能算出正确答案，因为真实的目录项数是数得出来的。
  f = setup(path);
  struct dinode d;
  iread(f, &d);
  d.nlink = 3;                                   // 假装崩溃留下了一个过大的链接数
  iwrite(f, &d);
  mount_(path);
  r = fsck(0);
  fix = fsck(1);
  iread(f, &d);
  printf("nlink reported=%d fixed=%d now=%u\n", r.nlink_bad, fix.fixed, d.nlink);

  // 检查的代价与磁盘大小成正比，与崩溃前的那一点工作量无关。
  for (uint32_t nb = 4096; nb <= 65536; nb *= 4) {
    mkfs(path, nb);
    uint32_t root = mkroot();
    for (int i = 0; i < 40; i++) {               // 不论磁盘多大，内容都是这 40 个三块的文件
      char name[NAMELEN];
      snprintf(name, sizeof name, "f%d", i);
      uint32_t fi = ialloc(T_FILE);
      dirlink(root, name, fi);
      fappend(fi, 3, 'A' + (uint8_t)(i % 26));
    }
    mount_(path);
    io.nread = 0;
    struct report c = fsck(0);
    printf("cost nblock=%u mib=%u ninode=%u files=40 payload=120 reads=%ld\n",
           nb, nb * BSIZE / (1024 * 1024), sb.ninode, c.reads);
  }
  return 0;
}
