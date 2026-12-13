// 第 3 步：让文件有名字。目录是一张从名字到 inode 号的表，路径按分隔符逐级解析；
// 硬链接是给同一个 inode 多挂一个名字，符号链接是一个内容为路径的文件。
// 用法：f3 <镜像文件> [目录里放多少个条目]
#include "mfs.h"

enum { MAXSYM = 8 };          // 解析一条路径时最多展开多少次符号链接

static struct super sb;

static void mount(const char *path) {
  uint8_t buf[BSIZE];
  img_open(path, 0);
  dread(0, buf);
  memcpy(&sb, buf, sizeof sb);
}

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
  uint32_t per = BSIZE / sizeof(struct dinode);
  dread(sb.inodestart + inum / per, buf);
  memcpy(d, buf + (inum % per) * sizeof *d, sizeof *d);
}

static void iwrite(uint32_t inum, const struct dinode *d) {
  uint8_t buf[BSIZE];
  uint32_t per = BSIZE / sizeof(struct dinode);
  dread(sb.inodestart + inum / per, buf);
  memcpy(buf + (inum % per) * sizeof *d, d, sizeof *d);
  dwrite(sb.inodestart + inum / per, buf);
}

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
  if (n >= NDIRECT + NINDIRECT) return 0;
  if (!d.addr[NDIRECT]) {
    if (!alloc) return 0;
    d.addr[NDIRECT] = balloc();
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

// 在目录 dp 里按名字找一项。目录项是定长的，所以这是一次线性扫描：一块一块地读进来，
// 在块里比较 16 个名字，找到为止。平均要扫过一半的目录，与条目数成正比。
static uint32_t dirlookup(uint32_t dp, const char *name) {
  struct dinode d;
  struct dirent block[BSIZE / sizeof(struct dirent)];
  iread(dp, &d);
  if (d.type != T_DIR) return 0;
  for (uint32_t off = 0; off < d.size; off += BSIZE) {
    uint32_t b = bmap(dp, off / BSIZE, 0);
    if (!b) break;
    dread(b, block);
    for (size_t i = 0; i < BSIZE / sizeof(struct dirent); i++)
      if (block[i].inum && strncmp(block[i].name, name, NAMELEN) == 0) return block[i].inum;
  }
  return 0;
}

// 往目录 dp 里添一项，优先填回已经空出来的槽，没有空槽才在末尾追加。
static int dirlink(uint32_t dp, const char *name, uint32_t inum) {
  struct dinode d;
  struct dirent de;
  iread(dp, &d);
  uint32_t off;
  for (off = 0; off < d.size; off += sizeof de) {
    if (fread_at(dp, off, (char *)&de, sizeof de) != (int)sizeof de) break;
    if (de.inum == 0) break;
  }
  memset(&de, 0, sizeof de);
  de.inum = inum;
  snprintf(de.name, NAMELEN, "%s", name);
  return fwrite_at(dp, off, (const char *)&de, sizeof de) == (int)sizeof de;
}

static uint32_t namex(const char *path, int follow, int depth, uint32_t *parent, char *last);

// 把路径从根开始逐级解析。每一级都是“读这一级目录的内容，在里面找下一个名字”。
// follow 为真时，中途遇到符号链接就把它的内容当成一条新路径接着解析，层数有上限。
static uint32_t namex(const char *path, int follow, int depth, uint32_t *parent, char *last) {
  if (depth > MAXSYM) return 0;
  uint32_t cur = 1;                              // 根目录固定是 1 号 inode
  const char *p = path;
  while (*p == '/') p++;
  while (*p) {
    char name[NAMELEN] = { 0 };
    size_t n = 0;
    while (p[n] && p[n] != '/' && n < NAMELEN - 1) n++;
    memcpy(name, p, n);
    p += n;
    while (*p == '/') p++;
    if (!*p && parent) {                         // 最后一级只交出父目录和名字
      *parent = cur;
      snprintf(last, NAMELEN, "%s", name);
      return dirlookup(cur, name);
    }
    uint32_t next = dirlookup(cur, name);
    if (!next) return 0;
    struct dinode d;
    iread(next, &d);
    if (d.type == T_SYM && (follow || *p)) {     // 中间一级是符号链接就必须展开
      char target[256] = { 0 };
      fread_at(next, 0, target, d.size < sizeof target - 1 ? d.size : sizeof target - 1);
      char rest[512];
      snprintf(rest, sizeof rest, "%s%s%s", target, *p ? "/" : "", p);
      return namex(rest, follow, depth + 1, parent, last);
    }
    cur = next;
  }
  return cur;
}

static uint32_t namei(const char *path) { return namex(path, 1, 0, NULL, NULL); }

// 按路径创建一个文件、目录或者符号链接，父目录必须已经存在。
static uint32_t create(const char *path, uint16_t type) {
  uint32_t dp = 0;
  char name[NAMELEN] = { 0 };
  if (namex(path, 0, 0, &dp, name) || !dp) return 0;
  uint32_t inum = ialloc(type);
  if (!inum) return 0;
  if (type == T_DIR) {                           // 目录自带 . 和 ..，父目录的链接数也要加一
    dirlink(inum, ".", inum);
    dirlink(inum, "..", dp);
    struct dinode d;
    iread(inum, &d);
    d.nlink = 2;
    iwrite(inum, &d);
    iread(dp, &d);
    d.nlink++;
    iwrite(dp, &d);
  }
  dirlink(dp, name, inum);
  return inum;
}

// 硬链接只是在另一个目录里再写一条指向同一个 inode 号的目录项，链接数加一。
static int hardlink(const char *oldp, const char *newp) {
  uint32_t inum = namei(oldp);
  if (!inum) return 0;
  struct dinode d;
  iread(inum, &d);
  if (d.type == T_DIR) return 0;                 // 不允许给目录做硬链接，否则目录树会成环
  uint32_t dp = 0;
  char name[NAMELEN] = { 0 };
  if (namex(newp, 0, 0, &dp, name) || !dp) return 0;
  d.nlink++;
  iwrite(inum, &d);
  return dirlink(dp, name, inum);
}

// 符号链接是一个普通的文件，内容就是目标的路径字符串。
static int mysymlink(const char *target, const char *newp) {
  uint32_t inum = create(newp, T_SYM);
  if (!inum) return 0;
  return fwrite_at(inum, 0, target, (uint32_t)strlen(target)) == (int)strlen(target);
}

// 删除一个名字：把目录项清空，链接数减一，减到零才释放 inode 与数据块。
static int unlinkpath(const char *path) {
  uint32_t dp = 0;
  char name[NAMELEN] = { 0 };
  uint32_t inum = namex(path, 0, 0, &dp, name);
  if (!inum) return 0;
  struct dinode d;
  struct dirent de;
  iread(dp, &d);
  for (uint32_t off = 0; off < d.size; off += sizeof de) {
    fread_at(dp, off, (char *)&de, sizeof de);
    if (de.inum == inum && strncmp(de.name, name, NAMELEN) == 0) {
      memset(&de, 0, sizeof de);
      fwrite_at(dp, off, (const char *)&de, sizeof de);
      break;
    }
  }
  iread(inum, &d);
  d.nlink--;
  if (d.nlink == 0) d.type = T_FREE;              // 真正的释放推迟到最后一个名字消失
  iwrite(inum, &d);
  return 1;
}

static uint16_t itype(uint32_t inum) {
  struct dinode d;
  iread(inum, &d);
  return d.type;
}

static uint16_t inlink(uint32_t inum) {
  struct dinode d;
  iread(inum, &d);
  return d.nlink;
}

int main(int argc, char **argv) {
  const char *path = argc > 1 ? argv[1] : "fs.img";
  int entries = argc > 2 ? atoi(argv[2]) : 200;

  // 格式化时建出根目录，它固定占 1 号 inode，挂载之后就从这里开始解析所有路径。
  img_open(path, 1);
  sb.magic = MAGIC;
  sb.nblock = NBLOCK;
  sb.ninode = NINODE;
  sb.imapstart = 1;
  sb.bmapstart = 2;
  sb.inodestart = 3;
  sb.datastart = sb.inodestart + NINODE * sizeof(struct dinode) / BSIZE;
  uint8_t zero[BSIZE];
  memset(zero, 0, sizeof zero);
  for (uint32_t b = 0; b < NBLOCK; b++) dwrite(b, zero);
  memcpy(zero, &sb, sizeof sb);
  dwrite(0, zero);
  memset(zero, 0, sizeof zero);
  for (uint32_t b = 0; b < sb.datastart; b++) bit_set(zero, b);
  dwrite(sb.bmapstart, zero);
  close(imgfd);
  mount(path);
  uint32_t root = ialloc(T_DIR);
  dirlink(root, ".", root);
  dirlink(root, "..", root);

  create("/a", T_DIR);
  create("/a/b", T_DIR);
  uint32_t c = create("/a/b/c", T_FILE);
  fwrite_at(c, 0, "hello", 5);

  long r0 = io.nread;
  uint32_t got = namei("/a/b/c");
  long lookup_reads = io.nread - r0;
  printf("resolve path=/a/b/c inum=%u root=%u reads=%ld levels=3\n", got, root, lookup_reads);

  hardlink("/a/b/c", "/d");
  char buf[16] = { 0 };
  fread_at(namei("/d"), 0, buf, 5);
  printf("hardlink same_inum=%d nlink=%u via_new=%s\n", namei("/d") == c, inlink(c), buf);
  unlinkpath("/a/b/c");
  memset(buf, 0, sizeof buf);
  fread_at(namei("/d"), 0, buf, 5);
  printf("unlink gone=%d nlink=%u still=%s type=%u\n", namei("/a/b/c") == 0, inlink(c), buf,
         itype(c));

  mysymlink("/d", "/s");
  uint32_t s = namex("/s", 0, 0, NULL, NULL);
  struct dinode sd;
  iread(s, &sd);
  char target[32] = { 0 };
  fread_at(s, 0, target, sd.size);
  memset(buf, 0, sizeof buf);
  fread_at(namei("/s"), 0, buf, 5);
  printf("symlink type=%u size=%u target=%s follows_to=%d via_link=%s\n", sd.type, sd.size,
         target, namei("/s") == c, buf);
  mysymlink("/nowhere", "/dangling");
  mysymlink("/loop", "/loop");
  printf("symlink dangling=%d loop=%d maxsym=%d\n", namei("/dangling") == 0,
         namei("/loop") == 0, MAXSYM);

  // 定长目录项加线性扫描的代价：条目越多，查最后一个名字要扫过的块越多。
  create("/big", T_DIR);
  uint32_t big = namei("/big");
  char nm[NAMELEN];
  uint32_t one = ialloc(T_FILE);            // 这些名字全指向同一个 inode，为的是不把 inode 用光
  for (int i = 0; i < entries; i++) {
    snprintf(nm, sizeof nm, "f%d", i);
    if (!dirlink(big, nm, one)) { entries = i; break; }
  }
  snprintf(nm, sizeof nm, "f%d", entries - 1);
  r0 = io.nread;
  dirlookup(big, nm);
  long scan_last = io.nread - r0;
  r0 = io.nread;
  dirlookup(big, "f0");
  long scan_first = io.nread - r0;
  printf("dirscan entries=%d per_block=%zu reads_first=%ld reads_last=%ld\n", entries,
         BSIZE / sizeof(struct dirent), scan_first, scan_last);
  return 0;
}
