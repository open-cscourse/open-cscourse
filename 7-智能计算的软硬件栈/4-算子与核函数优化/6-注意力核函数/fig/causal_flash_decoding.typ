#import "common.typ": *
#show: page-setup

#canvas(length: 0.78cm, {
  import draw: *

  // 左面板：因果掩码二维分块三区剪枝
  content((3.6, 7.15), title-txt[预填充因果掩码二维分块剪枝])
  rect((0.0, 0.0), (7.2, 6.75), radius: 0.15, fill: gray-f, stroke: 0.8pt + gray-s)

  content((3.8, 6.32), small[键值列分块 $K_0 dots K_3$])
  content((0.75, 4.35), small[$Q_0$\ \ $Q_1$\ \ $Q_2$\ \ $Q_3$])

  let gx = 1.45
  let gy = 5.35
  let cw = 1.25
  let ch = 0.82
  for r in range(4) {
    for c in range(4) {
      let x0 = gx + c * (cw + 0.10)
      let y1 = gy - r * (ch + 0.10)
      let y0 = y1 - ch
      if c < r {
        rbox(draw, (x0, y0), (x0 + cw, y1), small[满速块], fill: blue-f, stroke: blue-s)
      } else if c == r {
        rbox(draw, (x0, y0), (x0 + cw, y1), small[对角块], fill: orange-f, stroke: orange-s)
      } else {
        rbox(draw, (x0, y0), (x0 + cw, y1), small[跳过], fill: white, stroke: gray-s, w: 0.6pt)
      }
    }
  }

  rbox(draw, (0.30, 0.35), (6.90, 1.85), [#small[下三角免掩码计算，对角块比较 `c <= r`\ 上三角整块跳过，长序列省近半计算]], fill: white, stroke: gray-s)

  // 右面板：Flash-Decoding 沿键值序列维切分并行归约
  content((12.2, 7.15), title-txt[解码 Flash-Decoding 键值切分归约])
  rect((8.0, 0.0), (16.4, 6.75), radius: 0.15, fill: gray-f, stroke: 0.8pt + green-s)

  rbox(draw, (8.45, 5.45), (10.75, 6.35), small[键值段 $1$], fill: blue-f, stroke: blue-s)
  rbox(draw, (11.05, 5.45), (13.35, 6.35), small[键值段 $2$], fill: blue-f, stroke: blue-s)
  rbox(draw, (13.65, 5.45), (15.95, 6.35), small[键值段 $S$], fill: blue-f, stroke: blue-s)

  for cx in (9.60, 12.20, 14.80) {
    line((cx, 5.45), (cx, 4.70), stroke: 0.85pt + blue-s, mark: arr(blue-s))
  }

  rbox(draw, (8.45, 3.05), (10.75, 4.70), small[线程块 $1$\ $(O_1, "lse"_1)$], fill: green-f, stroke: green-s)
  rbox(draw, (11.05, 3.05), (13.35, 4.70), small[线程块 $2$\ $(O_2, "lse"_2)$], fill: green-f, stroke: green-s)
  rbox(draw, (13.65, 3.05), (15.95, 4.70), small[线程块 $S$\ $(O_S, "lse"_S)$], fill: green-f, stroke: green-s)

  for cx in (9.60, 12.20, 14.80) {
    line((cx, 3.05), (12.20, 2.05), stroke: 0.85pt + orange-s, mark: arr(orange-s))
  }

  rbox(draw, (8.45, 0.35), (15.95, 2.05), [按对数指数和权重精确归约\ #small[$O = sum_k exp("lse"_k - "lse"_"all") O_k$]], fill: orange-f, stroke: orange-s)
})
