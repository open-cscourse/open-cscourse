// 三类剪枝粒度的权重形态与硬件执行路径对比
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *
  let pw = 5.50
  let gap = 0.55

  let draw_grid(x0, y0, cs, mask, active_bg, active_c, group4: false) = {
    for r in range(4) {
      for c in range(8) {
        let on = mask.at(r).at(c) == 1
        let gx = x0 + c * cs
        let gy = y0 + (3 - r) * cs
        rect(
          (gx, gy),
          (gx + cs - 0.05, gy + cs - 0.05),
          radius: 0.05,
          fill: if on { active_bg } else { white },
          stroke: 0.6pt + (if on { active_c } else { c_grey.lighten(45%) }),
        )
      }
    }
    if group4 {
      rect((x0 - 0.04, y0 - 0.04), (x0 + 4 * cs - 0.01, y0 + 4 * cs - 0.01), stroke: (paint: c_orange, thickness: 0.9pt, dash: "dashed"))
      rect((x0 + 4 * cs - 0.01, y0 - 0.04), (x0 + 8 * cs - 0.01, y0 + 4 * cs - 0.01), stroke: (paint: c_orange, thickness: 0.9pt, dash: "dashed"))
    }
  }

  // 面板 1 非结构化剪枝
  let x1 = 0.0
  rect((x1, 0.0), (x1 + pw, 7.20), radius: 0.16, fill: bg_grey, stroke: 0.85pt + c_grey)
  content((x1 + pw / 2, 6.55), anchor: "center", text(weight: "bold", fill: c_grey)[非结构化剪枝])
  let m_un = (
    (1, 0, 0, 0, 1, 0, 1, 0),
    (0, 0, 1, 0, 0, 0, 0, 1),
    (1, 1, 0, 0, 0, 1, 0, 0),
    (0, 0, 0, 1, 0, 0, 1, 0),
  )
  draw_grid(x1 + 0.67, 3.60, 0.52, m_un, c_grey.lighten(60%), c_grey)
  content((x1 + pw / 2, 3.00), anchor: "center", small[任意坐标独立置零])
  box_node(draw, (x1 + 0.35, 0.40), (x1 + pw - 0.35, 2.45),
    small[精度保持上限最高 \ 间接索引打断合并访存 \ 稠密张量核心难加速],
    bg: white, c: c_grey, w: 0.75pt)

  // 面板 2 2:4 半结构化稀疏
  let x2 = pw + gap
  rect((x2, 0.0), (x2 + pw, 7.20), radius: 0.16, fill: bg_blue.lighten(55%), stroke: 0.9pt + c_blue)
  content((x2 + pw / 2, 6.55), anchor: "center", text(weight: "bold", fill: c_blue)[2:4 半结构化稀疏])
  let m_24 = (
    (0, 1, 1, 0, 1, 0, 1, 0),
    (1, 0, 1, 0, 0, 1, 0, 1),
    (1, 1, 0, 0, 0, 1, 1, 0),
    (0, 1, 0, 1, 1, 0, 0, 1),
  )
  draw_grid(x2 + 0.67, 3.60, 0.52, m_24, bg_blue, c_blue, group4: true)
  content((x2 + pw / 2, 3.00), anchor: "center", small(text(fill: c_orange)[每连续 4 元保留 2 个非零]))
  box_node(draw, (x2 + 0.35, 0.40), (x2 + pw - 0.35, 2.45),
    small[配 2 比特组内偏移索引 \ 对接硬件稀疏张量核心 \ 固定五成稀疏获两倍吞吐],
    bg: white, c: c_blue, w: 0.8pt)

  // 面板 3 整通道结构化剪枝
  let x3 = 2 * (pw + gap)
  rect((x3, 0.0), (x3 + pw, 7.20), radius: 0.16, fill: bg_green.lighten(55%), stroke: 0.9pt + c_green)
  content((x3 + pw / 2, 6.55), anchor: "center", text(weight: "bold", fill: c_green)[整通道结构化剪枝])
  let m_st = (
    (0, 1, 1, 0, 0, 1, 0, 1),
    (0, 1, 1, 0, 0, 1, 0, 1),
    (0, 1, 1, 0, 0, 1, 0, 1),
    (0, 1, 1, 0, 0, 1, 0, 1),
  )
  draw_grid(x3 + 0.28, 3.82, 0.38, m_st, bg_green, c_green)
  line((x3 + 3.40, 4.55), (x3 + 3.90, 4.55), stroke: 0.9pt + c_green, mark: arrow(c_green))
  for r in range(4) {
    for c in range(4) {
      let gx = x3 + 4.00 + c * 0.32
      let gy = 3.93 + (3 - r) * 0.32
      rect((gx, gy), (gx + 0.27, gy + 0.27), radius: 0.04, fill: bg_green, stroke: 0.6pt + c_green)
    }
  }
  content((x3 + pw / 2, 3.00), anchor: "center", small(text(fill: c_green)[整列剔除后物理收缩]))
  box_node(draw, (x3 + 0.35, 0.40), (x3 + pw - 0.35, 2.45),
    small[直接重排为稠密小矩阵 \ 无需专用稀疏硬件支持 \ 任意处理器直获加速],
    bg: white, c: c_green, w: 0.8pt)
})
