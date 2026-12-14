# 崩溃一致性

## 一次追加要改三处，八种现场里只有一种是对的

<!-- 大纲 崩溃一致性与恢复 -->

::: 上下
![](fig/three.svg){width=84%}

```c
  uint32_t b = bmap_of(&d, d.size / BSIZE, 1, 0);
  memset(buf, 'B', sizeof buf);
  if (mask & 1) dwrite(b, buf);
  if (mask & 2) bmap_store(b);
  if (mask & 4) { d.size += BSIZE; iwrite(inum, &d); }
  return b;
```
:::

八个子集里两个是良性的、四个破坏不变式、一个结构完好而内容是别人的。实测崩溃之后 46 号块被两个 inode 同时引用，写进一个文件的字节从另一个文件里读得出来。

## 检查器能修四类不一致，修不了第五类

::: 上下
![](fig/fsck.svg){width=78%}

```c
  for (uint32_t b = sb.datastart; b < sb.nblock; b++) {
    if (refcnt[b] > 1) r.shared++;
    if (refcnt[b] && !bit_get(bmap_, b)) {
      r.dangling++;
      if (repair) { bit_set(bmap_, b); bmap_store(b); r.fixed++; }
    }
    if (!refcnt[b] && bit_get(bmap_, b)) {
      r.leak++;
      if (repair) { bit_clr(bmap_, b); bmap_store(b); r.fixed++; }
    }
  }
```
:::

位图与引用计数两个方向的不一致都有唯一正确的答案，链接数也数得出来。一个块被两个 inode 引用时盘上没有任何信息能说明谁对，实测修复之后 `shared` 仍然是 1。

## 提交记录必须落在全部日志内容之后

<!-- 大纲 日志文件系统 -->

::: 上下
![](fig/wal.svg){width=74%}

```c
  if (!order) dwrite(sb.logstart, hbuf);
  for (uint32_t i = 0; i < lg.n; i++) dwrite(sb.logstart + 1 + i, lg.data[i]);
  dflush();
  if (order) dwrite(sb.logstart, hbuf);
  dflush();
  for (uint32_t i = 0; i < lg.n; i++) dwrite(lg.blk[i], lg.data[i]);
  memset(hbuf, 0, sizeof hbuf);
  dwrite(sb.logstart, hbuf);
```
:::

一个事务八次块写、两次刷盘，九个崩溃点实测全部恢复出一致的结构。把提交记录提前到日志内容之前，同样九个点里一个结构破损、三个把崩溃前就在的文件整个弄丢。

## 恢复读 4 个块，检查要读 149 个

::: {.并排 left=50%}
![](fig/fsckcost.svg){width=100%}

```c
  dread(sb.logstart, hbuf);
  memcpy(&h, hbuf, sizeof h);
  if (h.n == 0 || h.n > NLOG - 1) return 0;
  for (uint32_t i = 0; i < h.n; i++) {
    dread(sb.logstart + 1 + i, buf);
    dwrite(h.blocks[i], buf);
  }
```
:::

恢复的代价与日志大小成正比，检查的代价与磁盘大小成正比。镜像从 2 MiB 涨到 32 MiB，内容一个字节没变，检查要读的块数从 14 个涨到 149 个。

## 全日志写放大 3.2，只记元数据降到 2.2

::: 上下
![](fig/amp.svg){width=80%}

```c
  if (mode == 'm' || mode == 'w') {
    if (mode == 'm') {
      for (int k = 0; k < NPER; k++) dwrite(blk[k], buf);
      dflush();
    }
    log_begin();
    log_write(bmap_blockof(blk[0]), bmap_ + (blk[0] / (BSIZE * 8)) * BSIZE);
    log_write(inode_blockof(inum), ib);
    log_commit(1);
    if (mode == 'w') for (int k = 0; k < NPER; k++) dwrite(blk[k], buf);
    return;
  }
```
:::

省下的那一半换来一条必须守住的次序。去掉那次 `dflush` 让元数据先提交，实测崩溃之后新文件的第一个块读出来是上一个主人的 `SECRET`，而检查器报告一切正常。

## 改一个块，指针链上每一级都另写一份

<!-- 大纲 写时复制与日志结构 -->

::: 上下
![](fig/cow.svg){width=82%}

```c
  uint32_t nb = r.frontier++;
  dwrite(nb, buf);
  ind[n] = nb;
  uint32_t ni = r.frontier++;
  dwrite(ni, ind);
  nd.ind = ni;
  uint32_t nn = r.frontier++;
  dwrite(nn, &nd);
  r.ino[f] = nn;
  uint32_t nr = r.frontier++;
  dwrite(nr, &r);
  sb.root = nr;
  sb.gen++;
  sb_store();
```
:::

六个崩溃点里五个读到旧内容、一个读到新内容，没有一个落在中间。代价是 20 次单块改写新占 80 个块，相邻块号从 63 对降到 24 对。

## 所有写都追加，inode 映射表省下重写指针链

::: 上下
![](fig/lfs.svg){width=74%}

```c
  memset(buf, fill, sizeof buf);
  node[f].addr[n] = lfs_put(buf, f, (int)n);
  imapv[f] = lfs_put(&node[f], f, -1);
```
:::

改写一个块只要追加数据块和 inode 块两次写。实测 400 次随机改写，日志结构写了 800 个块却只跳 1 次，原地覆盖只写 400 个块却有 394 次落在不相邻的位置上。

## 清理的代价跟着占用率走，不跟着写入量走

![](fig/clean.svg){width=46%}

段区占用率 12% 时清理一段一个活块也不用搬，50% 时要搬 17.4 个，69% 时要搬 29.5 个，而一段才 32 个块。同样 400 次逻辑写，总块写数从 800 涨到 10086。

## write 返回之后，离落盘还差 512 倍

![](fig/sync.svg){width=64%}

本机实测每次 4 KiB 的写只要 4.3 微秒，折合每秒 905 MiB，可见数据只到了页缓存；加上 `fdatasync` 之后是 2212 微秒。这一切还要靠设备老实地执行刷缓存命令。
