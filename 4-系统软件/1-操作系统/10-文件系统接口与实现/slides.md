# 文件系统接口与实现

## 偏移不在描述符上，也不在文件上

<!-- 大纲 文件接口与三层结构 -->

::: {.并排 left=62%}
![](fig/fd.svg){width=100%}

```c
  int c = dup(a);
  memset(y, 0, sizeof y);
  if (read(c, y, 3) != 3) die("read");
```
:::

两次 open 得到的描述符各读到 `abc`，偏移互不相干；`dup` 出来的描述符读到 `def`，读完之后原来那个描述符的偏移也变成 6。

## 镜像里铺出的五段

<!-- 大纲 在一个普通文件里做出文件系统 -->

::: 上下
![](fig/layout.svg){width=88%}

```c
  sb.imapstart = 1;
  sb.bmapstart = sb.imapstart + imapblocks;
  sb.inodestart = sb.bmapstart + bmapblocks;
  sb.datastart = sb.inodestart + inodeblocks;
```
:::

各段的长度由块大小、块数和 inode 个数算出来，结果记进超级块。实测 2 MiB 的镜像里元数据只占 11 块，也就是全盘的 0.27%，可用块 4085 个，挂载只要两次块读。

## 直接块撑到 2560 字节，加一级间接跳到 68096

::: {.并排 left=52%}
![](fig/inode.svg){width=100%}

```c
  if (!d.addr[NDIRECT]) {
    if (!alloc) return 0;
    d.addr[NDIRECT] = balloc();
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
```
:::

上限涨了 26.6 倍而只多占一个块做索引，占 0.75%。代价在时间上，查前五个块的块号读一次 inode 就够，再往后要多读一次间接块。

## 目录是一张从名字到 inode 号的表

::: 上下
![](fig/dir.svg){width=82%}

```c
  for (uint32_t off = 0; off < d.size; off += BSIZE) {
    uint32_t b = bmap(dp, off / BSIZE, 0);
    if (!b) break;
    dread(b, block);
    for (size_t i = 0; i < BSIZE / sizeof(struct dirent); i++)
      if (block[i].inum && strncmp(block[i].name, name, NAMELEN) == 0) return block[i].inum;
  }
```
:::

目录和普通文件共用同一套 inode 与块映射，只是内容被规定成一串定长的目录项。实测解析 `/a/b/c` 读了 12 个块，级数每多一级就多读两个块。

## 一个 inode 多个名字，或者一个存着路径的文件

::: 上下
![](fig/link.svg){width=86%}

```c
    if (d.type == T_SYM && (follow || *p)) {
      char target[256] = { 0 };
      fread_at(next, 0, target, d.size < sizeof target - 1 ? d.size : sizeof target - 1);
      char rest[512];
      snprintf(rest, sizeof rest, "%s%s%s", target, *p ? "/" : "", p);
      return namex(rest, follow, depth + 1, parent, last);
    }
```
:::

硬链接只是再写一条指向同一个 inode 号的目录项，链接数加一；符号链接自己是一个文件，解析时把它的内容当成新路径重走一遍，所以要设展开层数的上限。

## 连续分配搬家 3697 次，索引分配一次也不搬

::: 上下
![](fig/alloc.svg){width=86%}

```c
      uint32_t next = start[f] + len[f];
      if (next < sb.nblock && !bit_get(bmap_, next)) {
        bit_set(bmap_, next);
        len[f]++;
        continue;
      }
      uint32_t ns = alloc_run(len[f] + 1);
      if (!ns) { failed++; continue; }
      moves++;
      copied += len[f];
```
:::

同一串交错追加下，连续分配白搬 36043 个块、103 次扩展因为找不到足够长的连续空闲而失败；链式与索引拿到的块序列相同，读最后一块前者要 20 次、后者只要 2 次。

## 缓存让重复的块不碰磁盘，锁让位图不被写坏

::: 上下
![](fig/cache.svg){width=78%}

```c
    if (uselock) pthread_mutex_lock(&lock);
    uint8_t snap[BSIZE];
    memcpy(snap, shared, sizeof snap);
    uint32_t pick = 0;
    for (uint32_t b = 11; b < NBLOCK; b++)
      if (!bit_get(snap, b)) { pick = b; break; }
    sched_yield();
    if (pick) {
      bit_set(snap, pick);
      memcpy(shared, snap, sizeof snap);
    }
    if (uselock) pthread_mutex_unlock(&lock);
```
:::

缓存放得下时第二遍扫描一次也不读磁盘，放不下时命中率归零；写回把 60 次磁盘写压成 22 次。临界区必须包住整段读改写，否则同一个块会被分给两个文件。

## 表观大小 67108865 字节，实际占用 4096 字节

<!-- 大纲 回到本机的真文件系统 -->

::: 上下
![](fig/sparse.svg){width=76%}

```c
  if (lseek(fd, (off_t)mib << 20, SEEK_SET) < 0) die("lseek");
  if (write(fd, "x", 1) != 1) die("write");
  if (fsync(fd) < 0) die("fsync");
  struct stat st;
  if (fstat(fd, &st) < 0) die("fstat");
```
:::

`st_size` 与 `st_blocks` 在稀疏文件上相差一万六千倍。同一个 `stat` 还能看见 inode 号、链接数和文件系统建议的读写粒度，与镜像里实现的那一套逐条对得上。

## 条目数涨十六倍，查找耗时几乎不变

![](fig/dirsize.svg){width=52%}

镜像里的定长目录项加线性扫描老老实实跟着条目数走，本机 ext4 从 1000 个条目涨到 16000 个，平均查找耗时从 2663 纳秒变成 2637 纳秒，靠的是按名字散列值组织的树形目录索引。

## 块组、区段与树形目录索引

![](fig/perf.svg){width=100%}

块组把元数据与数据交错放，针对的是寻道；区段用一条起始块加长度顶几百个块号，针对的是大文件；树形索引针对的是大目录。延迟分配则是把分配推迟到攒够一批之后再做。
