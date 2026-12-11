// 任务划分：同一个核函数，换一个划分方式就换一张分配表；任务规模大于核数时同一个核分两轮做。
// 方格是八个分块，格子里的数字是认领它的任务编号。数据由 ../code/p1.c 测得。
#import "common.typ": *
#show: base
#let cols = (accent.lighten(80%), accent.lighten(55%), accent.lighten(30%), luma(225))
#canvas(length: 1cm, {
  import draw: *
  // 两种划分方式的分配表
  let grid(x0, y0, title, owner, note) = {
    content((x0, y0 + 1.5), anchor: "west", small(title))
    content((x0 + 0.96, y0 + 1.12), anchor: "east", text(size: 5.5pt)[`p_t`])
    for p in range(4) {
      content((x0 + 1.36 + p * 0.78, y0 + 1.12), text(size: 5.5pt)[#p])
    }
    for c in range(2) {
      content((x0 + 0.96, y0 + 0.73 - c * 0.52), anchor: "east", text(size: 5.5pt)[`co_t` #c])
      for p in range(4) {
        let t = owner(c, p)
        rect((x0 + 1.0 + p * 0.78, y0 + 0.5 - c * 0.52), (x0 + 1.72 + p * 0.78, y0 + 0.96 - c * 0.52),
          fill: cols.at(t), stroke: 0.4pt + ink)
        content((x0 + 1.36 + p * 0.78, y0 + 0.73 - c * 0.52), text(size: 6pt)[#t])
      }
    }
    content((x0, y0 - 0.35), anchor: "west", text(size: 6pt, note))
  }
  grid(0.1, 1.2, [按输出通道划分，`taskDim` 取 2], (c, p) => c, [片外访存 399360 字节])
  grid(4.9, 1.2, [按输出位置划分，`taskDim` 取 4], (c, p) => p, [片外访存 378880 字节])
  // 任务规模大于核数
  content((9.9, 2.7), anchor: "west", small[`taskDim` 取 4、只占两个核])
  let u = 0.00007
  for (i, (core, a, b, t)) in ((0, 0, 17900, 0), (1, 0, 17900, 1), (0, 17900, 35800, 2),
    (1, 17900, 35800, 3)).enumerate() {
    let y = 2.1 - core * 0.55
    rect((9.9 + a * u, y), (9.9 + b * u, y + 0.45), fill: cols.at(t), stroke: 0.4pt + ink)
    content((9.9 + (a + b) / 2 * u, y + 0.22), text(size: 5.5pt)[任务 #t])
  }
  content((9.8, 2.32), anchor: "east", text(size: 5.5pt)[核 0])
  content((9.8, 1.77), anchor: "east", text(size: 5.5pt)[核 1])
  line((9.9, 1.4), (9.9 + 35800 * u, 1.4), stroke: 0.7pt + ink, mark: arrow(ink))
  content((9.9 + 35800 * u, 1.3), anchor: "north-east", text(size: 5.5pt)[35800 拍])
  content((9.9, 0.85), anchor: "west", text(size: 6pt)[四个核跑同样这四个任务只要 32500 拍，\ 片外访存一个字节也没变])
})
