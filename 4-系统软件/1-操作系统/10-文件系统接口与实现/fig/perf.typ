// 第 6 步：真实文件系统为了性能做的三件事。蓝色是各自新加入的结构。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ab = arrow(accent)
  // 块组：元数据与数据交错放，而不是把全部 inode 堆在盘的一头
  content((2.1, 4.5), small[块组])
  for g in range(3) {
    let x = g * 1.5
    cell(draw, x, 3.5, 0.3, 0.7, tiny[], col: accent, bg: accent.lighten(80%))
    cell(draw, x + 0.3, 3.5, 0.3, 0.7, tiny[], col: accent, bg: accent.lighten(60%))
    cell(draw, x + 0.6, 3.5, 0.85, 0.7, tiny[数据])
  }
  content((0.0, 3.3), anchor: "north-west", tiny[
    一个块组里有自己的位图、inode 和数据块，\
    一个目录和它下面的文件尽量放进同一个块组，\
    小文件的元数据与内容因此挨在一起。])
  // 区段：一条记录顶一串块号
  content((7.3, 4.5), small[区段])
  unit(draw, (5.6, 3.5), (9.0, 4.2), tiny[起始块 1024，长度 512], new: true)
  for i in range(8) {
    cell(draw, 5.6 + i * 0.42, 2.9, 0.42, 0.4, tiny[], bg: accent.lighten(85%))
  }
  line((7.3, 3.5), (7.3, 3.3), stroke: 0.9pt + accent, mark: ab)
  content((5.6, 2.7), anchor: "north-west", tiny[
    连续的一大段只用一条（起始块，长度）记下来，\
    大文件的索引从几千个块号压成几条记录。])
  // B 树目录
  content((12.0, 4.5), small[树形目录索引])
  unit(draw, (11.2, 3.8), (12.8, 4.2), tiny[按名字的散列值分叉], new: true)
  for i in range(3) {
    cell(draw, 10.2 + i * 1.2, 3.0, 1.0, 0.45, tiny[目录块], col: accent,
      bg: accent.lighten(85%))
    line((12.0, 3.8), (10.7 + i * 1.2, 3.45), stroke: 0.6pt + accent, mark: ab)
  }
  content((10.0, 2.8), anchor: "north-west", tiny[
    查一个名字只走树的几层，\
    条目数翻几十倍而耗时几乎不变。])
})
