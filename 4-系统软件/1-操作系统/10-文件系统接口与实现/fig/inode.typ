// 第 2 步：inode 里的 6 个块号，前 5 个是直接块，最后一个指向间接块。
// 蓝色是这一步新加的间接块这一级。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(ink)
  let ab = arrow(accent)
  // inode 的字段
  content((1.35, 4.95), tiny[32 字节的 inode])
  let fields = ([类型\ 2B], [链接数\ 2B], [大小\ 4B])
  for (i, f) in fields.enumerate() {
    cell(draw, i * 0.9, 4.0, 0.9, 0.6, tiny(f))
  }
  for i in range(5) {
    cell(draw, 0.0 + i * 0.54, 3.1, 0.54, 0.6, tiny[addr\ #i])
  }
  cell(draw, 2.7, 3.1, 0.9, 0.6, tiny[addr 5], col: accent, bg: accent.lighten(80%))
  // 直接块
  for i in range(5) {
    cell(draw, 5.0, 3.55 - i * 0.42, 1.5, 0.38, tiny[数据块])
    line((0.27 + i * 0.54, 3.1), (0.27 + i * 0.54, 2.8), (4.6, 2.8),
      (4.6, 3.74 - i * 0.42), (5.0, 3.74 - i * 0.42), stroke: 0.4pt + ink, mark: ar)
  }
  // 间接块
  cell(draw, 7.6, 2.4, 1.5, 1.8, tiny[间接块\ 512 字节\ 128 个块号], col: accent,
    bg: accent.lighten(88%))
  line((3.15, 3.1), (3.15, 1.6), (7.0, 1.6), (7.0, 3.3), (7.6, 3.3), stroke: 0.9pt + accent,
    mark: ab)
  for i in range(4) {
    cell(draw, 10.2, 3.9 - i * 0.45, 1.5, 0.4,
      tiny(if i == 3 { [第 128 个] } else { [数据块] }), col: accent, bg: accent.lighten(80%))
    line((9.1, 3.3), (9.7, 4.1 - i * 0.45), (10.2, 4.1 - i * 0.45), stroke: 0.4pt + accent,
      mark: ab)
  }
  content((0.0, 1.35), anchor: "north-west", tiny[
    只有 5 个直接块时，文件最大 5 × 512 = 2560 字节；添一个间接块之后，\
    上限跳到 (5 + 128) × 512 = 68096 字节，涨了 26.6 倍，代价是多占一个块做索引（0.75%），\
    而且查前 5 个块以外的块号要多读一次磁盘。])
})
