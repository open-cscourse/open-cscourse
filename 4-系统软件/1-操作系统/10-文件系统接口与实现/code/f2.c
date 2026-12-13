// 第 2 步：让这个文件系统能存下一个文件。inode 里先只有直接块指针，再加一个一级间接块，
// 实测文件大小的上限怎样跳上去，以及存一个大文件要额外付出多少个块做索引。
// 用法：f2 <镜像文件> direct|indirect
#include "mfs.h"

static struct super sb;
static int use_indirect = 1;

static void mkfs(const char *path) {
  img_open(path, 1);
  sb.magic = MAGIC;
  sb.nblock = NBLOCK;
  sb.ninode = NINODE;
  sb.imapstart = 1;
  sb.bmapstart = 2;
  sb.inodestart = sb.bmapstart + 1;
  sb.datastart = sb.inodestart + NINODE * sizeof(struct dinode) / BSIZE;
  uint8_t buf[BSIZE];
  memset(buf, 0, sizeof buf);
  for (uint32_t b = 0; b < NBLOCK; b++) dwrite(b, buf);
  memcpy(buf, &sb, sizeof sb);
  dwrite(0, buf);
  memset(buf, 0, sizeof buf);
  for (uint32_t b = 0; b < sb.datastart; b++) bit_set(buf, b);
  dwrite(sb.bmapstart, buf);
}

static void mount(const char *path) {
  uint8_t buf[BSIZE];
  img_open(path, 0);
  dread(0, buf);
  memcpy(&sb, buf, sizeof sb);
}

// 从块位图里找一个空闲块，置位之后把它清零再交出去。返回 0 表示磁盘满了。
static uint32_t balloc(void) {
  uint8_t m[BSIZE], z[BSIZE];
  dread(sb.bmapstart, m);
  for (uint32_t b = sb.datastart; b < sb.nblock; b++)
    if (!bit_get(m, b)) {
      bit_set(m, b);
      dwrite(sb.bmapstart, m);
      memset(z, 0, sizeof z);
      dwrite(b, z);
      return b;
    }
  return 0;
}

static void iread(uint32_t inum, struct dinode *d) {
  uint8_t buf[BSIZE];
  dread(sb.inodestart + inum / (BSIZE / sizeof(struct dinode)), buf);
  memcpy(d, buf + (inum % (BSIZE / sizeof(struct dinode))) * sizeof *d, sizeof *d);
}

static void iwrite(uint32_t inum, const struct dinode *d) {
  uint8_t buf[BSIZE];
  uint32_t per = BSIZE / sizeof(struct dinode);
  dread(sb.inodestart + inum / per, buf);
  memcpy(buf + (inum % per) * sizeof *d, d, sizeof *d);
  dwrite(sb.inodestart + inum / per, buf);
}

// 从 inode 位图里取一个空闲 inode，写回一个类型非空的空文件。
static uint32_t ialloc(uint16_t type) {
  uint8_t m[BSIZE];
  dread(sb.imapstart, m);
  for (uint32_t i = 1; i < sb.ninode; i++)
    if (!bit_get(m, i)) {
      bit_set(m, i);
      dwrite(sb.imapstart, m);
      struct dinode d;
      memset(&d, 0, sizeof d);
      d.type = type;
      d.nlink = 1;
      iwrite(i, &d);
      return i;
    }
  return 0;
}

// 把文件里的第 n 个块翻译成磁盘上的块号。alloc 为真时顺便把还没有的块分配出来。
// 前 NDIRECT 个块号直接存在 inode 里，再往后的块号存在一个间接块中，要多读一次磁盘。
static uint32_t bmap(uint32_t inum, uint32_t n, int alloc) {
  struct dinode d;
  iread(inum, &d);
  if (n < NDIRECT) {
    if (!d.addr[n] && alloc) {
      d.addr[n] = balloc();
      iwrite(inum, &d);
    }
    return d.addr[n];
  }
  if (!use_indirect || n >= NDIRECT + NINDIRECT) return 0;
  if (!d.addr[NDIRECT]) {
    if (!alloc) return 0;
    d.addr[NDIRECT] = balloc();                 // 间接块本身也要占一个数据块
    if (!d.addr[NDIRECT]) return 0;
    iwrite(inum, &d);
  }
  uint32_t tab[NINDIRECT];
  dread(d.addr[NDIRECT], tab);
  if (!tab[n - NDIRECT] && alloc) {
    tab[n - NDIRECT] = balloc();
    dwrite(d.addr[NDIRECT], tab);
  }
  return tab[n - NDIRECT];
}

// 往文件的 off 处写 len 个字节，跨块时逐块处理，写完更新 inode 里的大小。
static int fwrite_at(uint32_t inum, uint32_t off, const char *src, uint32_t len) {
  uint8_t buf[BSIZE];
  uint32_t done = 0;
  while (done < len) {
    uint32_t b = bmap(inum, (off + done) / BSIZE, 1);
    if (!b) break;
    uint32_t in = (off + done) % BSIZE, m = BSIZE - in;
    if (m > len - done) m = len - done;
    dread(b, buf);
    memcpy(buf + in, src + done, m);
    dwrite(b, buf);
    done += m;
  }
  struct dinode d;
  iread(inum, &d);
  if (off + done > d.size) {
    d.size = off + done;
    iwrite(inum, &d);
  }
  return (int)done;
}

static int fread_at(uint32_t inum, uint32_t off, char *dst, uint32_t len) {
  uint8_t buf[BSIZE];
  struct dinode d;
  iread(inum, &d);
  if (off >= d.size) return 0;
  if (off + len > d.size) len = d.size - off;
  uint32_t done = 0;
  while (done < len) {
    uint32_t b = bmap(inum, (off + done) / BSIZE, 0);
    if (!b) break;
    uint32_t in = (off + done) % BSIZE, m = BSIZE - in;
    if (m > len - done) m = len - done;
    dread(b, buf);
    memcpy(dst + done, buf + in, m);
    done += m;
  }
  return (int)done;
}

// 数一个 inode 占用的数据块与索引块，用来算索引的开销。
static void count_blocks(uint32_t inum, uint32_t *data, uint32_t *index) {
  struct dinode d;
  iread(inum, &d);
  *data = *index = 0;
  for (uint32_t i = 0; i < NDIRECT; i++) *data += d.addr[i] != 0;
  if (d.addr[NDIRECT]) {
    uint32_t tab[NINDIRECT];
    (*index)++;
    dread(d.addr[NDIRECT], tab);
    for (uint32_t i = 0; i < NINDIRECT; i++) *data += tab[i] != 0;
  }
}

int main(int argc, char **argv) {
  const char *path = argc > 1 ? argv[1] : "fs.img";
  use_indirect = argc > 2 && strcmp(argv[2], "direct") == 0 ? 0 : 1;
  mkfs(path);
  close(imgfd);
  mount(path);

  uint32_t inum = ialloc(T_FILE);
  char page[BSIZE];
  for (int i = 0; i < BSIZE; i++) page[i] = (char)('A' + i % 26);

  // 一块一块地往后追加，直到写不动为止，停下的地方就是这种索引结构的上限。
  uint32_t total = 0;
  for (;;) {
    int n = fwrite_at(inum, total, page, BSIZE);
    if (n != BSIZE) { total += (uint32_t)n; break; }
    total += BSIZE;
  }

  char back[BSIZE];
  uint32_t last = total - BSIZE;
  int got = fread_at(inum, last, back, BSIZE);
  int same = got == BSIZE && memcmp(back, page, BSIZE) == 0;

  uint32_t data, index;
  count_blocks(inum, &data, &index);
  long r0 = io.nread;
  bmap(inum, 0, 0);                   // 查第 0 个块的块号，读一次 inode 就够
  long maps_first = io.nread - r0;
  r0 = io.nread;
  bmap(inum, last / BSIZE, 0);        // 查最后一个块的块号，还要再读一次间接块
  long maps_last = io.nread - r0;

  printf("%s ndirect=%d nindirect=%d maxbytes=%u maxblocks=%u readback=%s\n",
         use_indirect ? "indirect" : "direct", NDIRECT, use_indirect ? NINDIRECT : 0,
         total, total / BSIZE, same ? "ok" : "bad");
  printf("cost data=%u index=%u index_pct=%.2f maps_first=%ld maps_last=%ld\n",
         data, index, 100.0 * index / (data + index), maps_first, maps_last);
  return 0;
}
