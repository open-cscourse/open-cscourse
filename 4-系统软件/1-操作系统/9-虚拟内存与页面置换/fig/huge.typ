// 第 5 步：同一片 512 MiB 由 4 KiB 页和 2 MiB 页支撑时，遍历少走一级、表项少了五百多倍。
// 两种情形的随机访问耗时由 ../code/v6.c 在本机测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let col(x, title, levels, leaf, note, c) = {
    content((x + 1.4, 4.75), anchor: "south", small(title))
    for (i, l) in levels.enumerate() {
      let y = 3.9 - i * 0.78
      unit(draw, (x, y), (x + 2.8, y + 0.6), small(l), col: c,
        bg: if c == accent { accent.lighten(88%) } else { grey })
      if i > 0 {
        line((x + 1.4, y + 0.78), (x + 1.4, y + 0.6), stroke: 0.8pt + c, mark: arrow(c))
      }
    }
    let y = 3.9 - levels.len() * 0.78
    unit(draw, (x, y), (x + 2.8, y + 0.6), small(leaf), col: c,
      bg: if c == accent { accent.lighten(74%) } else { luma(215) })
    line((x + 1.4, y + 0.78), (x + 1.4, y + 0.6), stroke: 0.8pt + c, mark: arrow(c))
    content((x + 1.4, y - 0.2), anchor: "north", small(note))
  }
  col(0.3, [4 KiB 页], ([第 4 级], [第 3 级], [第 2 级], [第 1 级]),
    [131072 个叶子表项], [随机访问 80 纳秒], ink)
  col(4.2, [2 MiB 页（少走一级）], ([第 4 级], [第 3 级]),
    [256 个叶子表项], [随机访问 42 纳秒], accent)
  content((7.6, 3.0), anchor: "north-west", small[
    一个表项管住的地址\ 从 4 KiB 变成 2 MiB，\ 翻译缓存的覆盖范围\ 大五百一十二倍])
})
