// 元素个数不是宽度的整数倍时，末尾剩下的几个元素装不满一整包，只能另写一段标量代码处理。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let c = 0.3                      // 一个元素格子的边长
  // 画一包 w 个元素
  let pack(x, y, w, col) = {
    for j in range(w) {
      rect((x + j * c, y), (x + j * c + c, y + c), stroke: 0.6pt + col,
        fill: col.lighten(85%))
    }
    rect((x, y), (x + w * c, y + c), stroke: 0.9pt + col)
  }
  let row(y, w, npack, label, tailtext) = {
    content((-0.25, y + c / 2), anchor: "east", small(label))
    let x = 0
    for k in range(3) {
      pack(x, y, w, accent)
      x += w * c + 0.16
    }
    content((x + 0.28, y + c / 2), small[⋯])
    x += 0.72
    pack(x, y, w, accent)
    x += w * c + 0.16
    for j in range(3) {
      rect((x + j * c, y), (x + j * c + c, y + c), stroke: 0.9pt + warn,
        fill: warn.lighten(85%))
    }
    content((x + 3 * c + 0.2, y + c / 2), anchor: "west", text(size: 6.5pt, fill: warn, tailtext))
    content((x - 0.16 - w * c / 2, y - 0.1), anchor: "north", small[第 #npack 包])
  }
  row(1.3, 4, [250], [宽度 4], [剩 3 个])
  row(0.0, 8, [125], [宽度 8], [剩 3 个])
  content((-0.25, 2.1), anchor: "west", small[数组有 1003 个元素])
})
