// 同一块缓冲区在三组不同的形状与步长下被看成三个不同的张量。格子里写的是这个位置
// 要到缓冲区的第几个元素上去取，由 offset + i·stride[0] + j·stride[1] 算出。
#import "common.typ": *
#show: base
#let w = 0.52
#let h = 0.42
#canvas(length: 1cm, {
  import draw: *
  // 缓冲区：12 个元素排成一行，下面标出下标
  content((-0.15, 6.0 + h / 2), anchor: "east", small[缓冲区])
  for k in range(12) {
    cell(draw, k * w, 6.0, w, h, str(k), if k == 5 { accent.lighten(55%) } else { grey })
  }
  line((-0.1, 5.85), (12 * w + 0.1, 5.85), stroke: 0.5pt + luma(150))
  content((12 * w / 2, 5.6), anchor: "north", small[一块连续的内存，本身没有形状])
  // 三个视图
  let view(x0, name, rows, cols, st0, st1, off) = {
    content((x0, 4.6), anchor: "west", small(text(fill: accent)[#name]))
    content((x0, 4.28), anchor: "west", tiny[形状 #rows×#cols，偏移 #off])
    content((x0, 4.04), anchor: "west", tiny[步长 (#st0, #st1)])
    for i in range(rows) {
      for j in range(cols) {
        let k = off + i * st0 + j * st1
        cell(draw, x0 + j * w, 3.75 - (i + 1) * h, w, h, str(k),
          if k == 5 { accent.lighten(55%) } else { white })
      }
    }
    // 从缓冲区里那一格引一条线下来
    line((5 * w + w / 2, 5.95), (x0 + w / 2, 3.75 + 0.08),
      stroke: (paint: accent, thickness: 0.6pt, dash: "dashed"))
  }
  view(0.0, [原张量], 3, 4, 4, 1, 0)
  view(3.2, [转置], 4, 3, 1, 4, 0)
  view(6.2, [切片], 3, 2, 4, 1, 1)
  content((0.0, 1.78), anchor: "north-west", small[三个视图共享同一底层缓冲区指针 `buf`。])
})
