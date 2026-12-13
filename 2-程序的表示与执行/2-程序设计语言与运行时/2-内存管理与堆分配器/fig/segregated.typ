// 第 3 步：按大小类分桶。蓝色是这一步新加的小块快路径，桶里的块大小完全相同，
// 取一块既不必比较也不必分割；灰色是大块走的那条路，仍然要在桶里找。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let h = 0.44
  let bw = 1.1
  let rows = (
    ([32], 2, true), ([48], 2, true), ([64], 3, true), ([⋮], 0, true), ([512], 2, true),
    ([513–1024], 2, false), ([⋮], 0, false), ([32769 以上], 1, false),
  )
  let n = rows.len()
  for (i, r) in rows.enumerate() {
    let (name, cnt, fast) = r
    let y = (n - 1 - i) * (h + 0.14)
    let c = if fast { accent } else { ink }
    content((1.55, y + h / 2), anchor: "east", tiny(text(fill: c, name)))
    if cnt == 0 { continue }
    rect((1.7, y), (1.7 + 0.3, y + h), stroke: 0.8pt + c, fill: c.lighten(55%))
    for k in range(cnt) {
      let x = 2.5 + k * (bw + 0.45)
      rect((x, y), (x + bw, y + h), stroke: 0.8pt + c, fill: c.lighten(88%))
      line((x - 0.45, y + h / 2), (x, y + h / 2), stroke: 0.7pt + c, mark: arrow(c))
    }
  }
  content((0.9, n * (h + 0.14) + 0.05), anchor: "south", tiny[桶（按块的大小）])
  content((3.6, n * (h + 0.14) + 0.05), anchor: "south", tiny[桶里挂着的空闲块])
  // 两条路径
  let yf = 5 * (h + 0.14) + h / 2      // 64 字节那一行
  let yl = 2 * (h + 0.14) + h / 2      // 513 到 1024 字节那一行
  line((7.0, yf), (6.8, yf), stroke: 1pt + accent, mark: arrow(accent))
  content((7.1, yf), anchor: "west",
    tiny(text(fill: accent)[`malloc(40)` 要一个 64 字节的块，\ 直接取这个桶的表头，不比较也不分割]))
  line((7.0, yl), (5.25, yl), stroke: 1pt + ink, mark: arrow(ink))
  content((7.1, yl), anchor: "west",
    tiny[`malloc(1000)` 要一个 1024 字节的块，\ 在这个桶里看前四个，取剩余最少的那个])
})
