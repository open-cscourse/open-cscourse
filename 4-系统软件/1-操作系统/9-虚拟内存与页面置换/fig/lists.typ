// 第 4 步：Linux 用活跃与不活跃两条链近似最近最少使用，页在两条链之间升降。
// 本机的 512 MiB 实测迁移由 ../code/v4.c 测得，各条出口的代价各不相同。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let strip(x1, y, x2, c, n) = {
    for i in range(n) {
      let w = (x2 - x1) / n
      rect((x1 + i * w, y), (x1 + (i + 1) * w, y + 0.5),
        fill: c.lighten(if calc.rem(i, 2) == 0 { 80% } else { 88% }), stroke: 0.5pt + c)
    }
  }
  // 两条链
  unit(draw, (2.4, 3.3), (7.4, 4.15), [], col: accent, bg: white)
  strip(2.5, 3.5, 7.3, accent, 10)
  content((2.4, 4.25), anchor: "south-west", small[活跃链：最近被用过])
  unit(draw, (2.4, 1.15), (7.4, 2.0), [], col: ink, bg: white)
  strip(2.5, 1.35, 7.3, ink, 10)
  content((2.4, 1.05), anchor: "north-west", small[不活跃链：最近没被用过])

  // 新页从这里进来
  unit(draw, (0.1, 1.2), (2.0, 1.95), small[新读进来的\ 文件页或匿名页], new: true)
  line((2.0, 1.575), (2.4, 1.575), stroke: 1pt + accent, mark: arrow(accent))

  // 升降
  line((3.0, 2.0), (3.0, 3.3), stroke: 1.1pt + accent, mark: arrow(accent))
  content((3.15, 2.95), anchor: "west", tiny(text(fill: accent)[又被访问：升回活跃链]))
  line((6.8, 3.3), (6.8, 2.0), stroke: 1.1pt + ink, mark: arrow(ink))
  content((6.65, 2.35), anchor: "east", tiny[扫描发现访问位为 0：降到不活跃链])

  // 从不活跃链尾出去的三条路，代价各不相同
  unit(draw, (8.4, 2.5), (12.6, 3.1), small[干净的文件页：直接丢弃])
  unit(draw, (8.4, 1.75), (12.6, 2.35), small[脏的文件页：先写回文件])
  unit(draw, (8.4, 1.0), (12.6, 1.6), small[匿名页：写进交换区], col: warn,
    bg: warn.lighten(93%))
  content((12.8, 1.3), anchor: "west", tiny(text(fill: warn)[本机没有\ 交换区]))
  for y in (2.8, 2.05, 1.3) {
    line((7.4, 1.575), (7.9, 1.575), (7.9, y), (8.4, y), stroke: 0.8pt + ink, mark: arrow(ink))
  }
})
