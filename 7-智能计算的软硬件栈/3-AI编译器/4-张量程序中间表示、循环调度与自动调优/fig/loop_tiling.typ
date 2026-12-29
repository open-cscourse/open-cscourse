// 7.3.4 循环拆分与重排（split + reorder）二维分块访存局部性对比
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左面板 朴素长步长扫描
  box_node(draw, (0.0, 0.2), (7.8, 6.4), [], tone: "grey")
  content((3.9, 5.92), anchor: "center", small[朴素三重循环长步长扫描])

  let gx0 = 2.1
  let gy0 = 2.35
  let cs = 0.82
  for r in range(4) {
    for c in range(4) {
      let x = gx0 + c * cs
      let y = gy0 + (3 - r) * cs
      rect((x, y), (x + cs - 0.08, y + cs - 0.08), radius: 0.06, fill: white, stroke: 0.7pt + c_grey)
    }
    let ym = gy0 + (3 - r) * cs + (cs - 0.08) / 2
    line((gx0 + 0.12, ym), (gx0 + 4 * cs - 0.22, ym), stroke: 0.9pt + c_orange, mark: arrow(c_orange))
  }

  box_node(draw, (0.4, 0.55), (7.4, 2.0),
    small[沿归约轴跨行读取右矩阵 `B[k * N + j]` \ 跨度达 8 KiB 反复冲刷一级缓存行],
    tone: "orange")

  // 中间原语箭头
  line((7.9, 3.4), (9.9, 3.4), stroke: 0.95pt + c_blue, mark: arrow(c_blue))
  content((8.9, 4.05), anchor: "center", small(text(fill: c_blue)[`split` 拆分]))
  content((8.9, 2.8), anchor: "center", small(text(fill: c_blue)[`reorder` 重排]))

  // 右面板 二维分块驻留扫描
  box_node(draw, (10.0, 0.2), (17.8, 6.4), [], tone: "blue")
  content((13.9, 5.92), anchor: "center", small(text(fill: c_blue)[二维分块驻留片上缓存遍历]))

  let tx0 = 12.0
  let fills = (bg_blue, bg_green, bg_green, bg_blue)
  let strokes = (c_blue, c_green, c_green, c_blue)
  for tr in range(2) {
    for tc in range(2) {
      let tid = tr * 2 + tc
      let bx = tx0 + tc * (2 * cs + 0.22)
      let by = gy0 + (1 - tr) * (2 * cs + 0.22) - 0.12
      rect((bx - 0.07, by - 0.07), (bx + 2 * cs - 0.01, by + 2 * cs - 0.01),
        radius: 0.08, fill: fills.at(tid), stroke: 0.9pt + strokes.at(tid))
      for r in range(2) {
        for c in range(2) {
          let x = bx + c * cs
          let y = by + (1 - r) * cs
          rect((x, y), (x + cs - 0.09, y + cs - 0.09), radius: 0.05, fill: white, stroke: 0.65pt + c_grey)
        }
      }
      line((bx + 0.18, by + 1.18), (bx + 1.38, by + 1.18), (bx + 0.18, by + 0.36), (bx + 1.38, by + 0.36),
        stroke: 0.8pt + strokes.at(tid), mark: arrow(strokes.at(tid)))
    }
  }

  box_node(draw, (10.4, 0.55), (17.4, 2.0),
    small[子块 $B_M times B_K$ 与 $B_K times B_N$ 常驻片上缓存 \ 算术强度随块宽线性提升且最内层连续访存],
    tone: "green")
})
