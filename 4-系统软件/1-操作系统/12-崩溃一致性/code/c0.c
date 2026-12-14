// 第 0 步：给文件追加一个块要改三处——数据块、块位图、inode。写出这三处的任意子集都是一个
// 崩溃现场，这一步把八种现场逐个造出来，看看每一种之后文件系统处在什么状态。
#include "scene.h"

static const char *path;

int main(int argc, char **argv) {
  path = argc > 1 ? argv[1] : "c0.img";
  uint32_t f = setup(path);
  printf("datastart=%u ninode=%u\n", sb.datastart, sb.ninode);

  for (int mask = 0; mask < 8; mask++) {
    f = setup(path);
    uint32_t b = append_masked(f, mask);
    // 重新挂载，只看盘上留下了什么
    mount_(path);
    struct dinode d;
    uint8_t buf[BSIZE];
    iread(f, &d);
    dread(b, buf);
    int used = bit_get(bmap_, b);
    int reach = d.size / BSIZE > 2;                 // inode 是否已经指向这个块
    int fresh = buf[0] == 'B';
    const char *verdict = !reach && !used ? "lost"       // 一致，只是这次写丢了
                        : !reach && used ? "leak"        // 位图占着，没有 inode 引用它
                        : reach && !used ? "dangling"    // 被引用，位图却说它空闲
                        : fresh ? "ok" : "garbage";      // 都对上了，但内容可能是旧的
    printf("scene=%d%d%d block=%u size=%u used=%d content=%c verdict=%s\n",
           (mask >> 2) & 1, (mask >> 1) & 1, mask & 1, b, d.size, used, fresh ? 'B' : '.',
           verdict);
  }

  // “被引用但位图说空闲”为什么是最坏的一种：重启之后别的文件会把同一个块分走。
  f = setup(path);
  uint32_t b = append_masked(f, 5);                 // 数据与 inode 落了盘，位图没有
  mount_(path);
  uint32_t g = ialloc(T_FILE);
  dirlink(1, "g", g);
  fappend(g, 1, 'C');
  struct dinode dg;
  iread(g, &dg);
  uint8_t buf[BSIZE];
  dread(b, buf);
  printf("shared block=%u g_block=%u same=%d f_sees=%c\n", b, dg.addr[0],
         dg.addr[0] == b, buf[0]);
  return 0;
}
