// 共享内存朴素行优先 32 路列读冲突与异或交错重排（Swizzle）零冲突对照
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 左侧：朴素行优先排布
  rect((0, 0.2), (8.0, 6.9), radius: 0.16, fill: grey-f, stroke: 0.8pt + orange-s)
  content((4.0, 6.4), anchor: "center", text(weight: "bold", fill: orange-s)[朴素行优先排布（同列读取 32 路冲突）])

  for c in range(4) {
    let xc = 1.65 + c * 1.52 + 0.65
    content((xc, 5.75), anchor: "center", small[体 #c])
  }
  for r in range(4) {
    let y0 = 4.65 - r * 0.82
    content((0.95, y0 + 0.34), anchor: "center", small[行 #r])
    for c in range(4) {
      let x0 = 1.65 + c * 1.52
      let hit = c == 0
      card(
        draw,
        (x0, y0),
        (x0 + 1.32, y0 + 0.68),
        small[列 #c],
        fill: if hit { orange-f } else { white },
        stroke-c: if hit { orange-s } else { grey-s },
      )
    }
  }

  // 全部汇聚到存储体 0
  line((1.65 + 0.66, 2.19), (1.65 + 0.66, 1.55), stroke: 1.1pt + orange-s, mark: arrow-mark(orange-s))
  card(
    draw,
    (0.40, 0.45),
    (7.60, 1.50),
    [逻辑列 0 全落入体 0，串行阻塞 32 拍],
    fill: orange-f,
    stroke-c: orange-s,
  )

  // 右侧：异或交错重排 phys_col = col ^ row
  let rx = 8.8
  rect((rx, 0.2), (16.8, 6.9), radius: 0.16, fill: grey-f, stroke: 0.8pt + green-s)
  content((rx + 4.0, 6.4), anchor: "center", text(weight: "bold", fill: green-s)[异或重排 `col ^ row`（单拍并行零冲突）])

  for c in range(4) {
    let xc = rx + 1.65 + c * 1.52 + 0.65
    content((xc, 5.75), anchor: "center", small[体 #c])
  }
  let xor4 = ((0, 1, 2, 3), (1, 0, 3, 2), (2, 3, 0, 1), (3, 2, 1, 0))
  for r in range(4) {
    let y0 = 4.65 - r * 0.82
    content((rx + 0.95, y0 + 0.34), anchor: "center", small[行 #r])
    for phys-c in range(4) {
      let log-c = xor4.at(r).at(phys-c)
      let x0 = rx + 1.65 + phys-c * 1.52
      let hit = log-c == 0
      card(
        draw,
        (x0, y0),
        (x0 + 1.32, y0 + 0.68),
        small[列 #log-c],
        fill: if hit { green-f } else { white },
        stroke-c: if hit { green-s } else { grey-s },
      )
    }
  }

  for c in range(4) {
    let x-mid = rx + 1.65 + c * 1.52 + 0.66
    line((x-mid, 2.19), (x-mid, 1.55), stroke: 0.9pt + green-s, mark: arrow-mark(green-s))
  }
  card(
    draw,
    (rx + 0.40, 0.45),
    (rx + 7.60, 1.50),
    [逻辑列 0 散落各存储体，1 拍并行读出],
    fill: green-f,
    stroke-c: green-s,
  )
})
