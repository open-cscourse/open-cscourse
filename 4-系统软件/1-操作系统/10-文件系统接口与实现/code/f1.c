// 第 1 步：在一个普通文件里铺出超级块、两张位图、inode 表和数据区，
// 然后把它“挂载”起来，也就是打开镜像、读出超级块、认出魔数。
// 用法：f1 <镜像文件>
#include "mfs.h"

static struct super sb;

// 格式化：按布局算出各段的起止，把超级块写进 0 号块，再把元数据占用的块在位图里置位。
static void mkfs(const char *path) {
  img_open(path, 1);
  uint32_t imapblocks = (NINODE + BSIZE * 8 - 1) / (BSIZE * 8);
  uint32_t bmapblocks = (NBLOCK + BSIZE * 8 - 1) / (BSIZE * 8);
  uint32_t inodeblocks = (NINODE * sizeof(struct dinode) + BSIZE - 1) / BSIZE;
  sb.magic = MAGIC;
  sb.nblock = NBLOCK;
  sb.ninode = NINODE;
  sb.imapstart = 1;
  sb.bmapstart = sb.imapstart + imapblocks;
  sb.inodestart = sb.bmapstart + bmapblocks;
  sb.datastart = sb.inodestart + inodeblocks;

  uint8_t buf[BSIZE];
  memset(buf, 0, sizeof buf);
  for (uint32_t b = 0; b < NBLOCK; b++) dwrite(b, buf);   // 先把整个镜像清零
  memcpy(buf, &sb, sizeof sb);
  dwrite(0, buf);

  memset(buf, 0, sizeof buf);               // 元数据自己占掉的块在块位图里置位
  for (uint32_t b = 0; b < sb.datastart; b++) bit_set(buf, b);
  dwrite(sb.bmapstart, buf);
}

// 挂载：打开镜像，读出 0 号块，核对魔数，此后内核才知道各段在哪里。
static void mount(const char *path) {
  uint8_t buf[BSIZE];
  img_open(path, 0);
  dread(0, buf);
  memcpy(&sb, buf, sizeof sb);
  if (sb.magic != MAGIC) {
    fprintf(stderr, "不是本格式的镜像\n");
    exit(1);
  }
}

int main(int argc, char **argv) {
  const char *path = argc > 1 ? argv[1] : "fs.img";
  mkfs(path);
  close(imgfd);
  io.nread = io.nwrite = 0;
  mount(path);

  uint8_t buf[BSIZE];
  dread(sb.bmapstart, buf);
  uint32_t used = 0;
  for (uint32_t b = 0; b < sb.nblock; b++) used += (uint32_t)bit_get(buf, b);
  uint32_t meta = sb.datastart;
  printf("layout bsize=%d nblock=%u bytes=%u super=1 imap=%u bmap=%u inodes=%u data=%u\n",
         BSIZE, sb.nblock, sb.nblock * BSIZE, sb.bmapstart - sb.imapstart,
         sb.inodestart - sb.bmapstart, sb.datastart - sb.inodestart,
         sb.nblock - sb.datastart);
  printf("mount magic=%08x datastart=%u used=%u free=%u meta_pct=%.2f mount_reads=%ld\n",
         sb.magic, sb.datastart, used, sb.nblock - used, 100.0 * meta / sb.nblock, io.nread);
  printf("sizes super=%zu dinode=%zu dirent=%zu inodes_per_block=%zu\n",
         sizeof(struct super), sizeof(struct dinode), sizeof(struct dirent),
         BSIZE / sizeof(struct dinode));
  return 0;
}
