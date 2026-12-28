// 三类剪枝粒度形态与稠密张量物理收缩对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let pw = 4.35
  let gap = 0.48
  // 总宽 = 3 * 4.35 + 2 * 0.48 = 14.01 cm

  let draw_grid(x0, y0, cs, mask, group4: false, col_drop: ()) = {
    for r in range(4) {
      for c in range(8) {
        let active = mask.at(r).at(c) == 1
        let gx = x0 + c * cs
        let gy = y0 + (3 - r) * cs
        let fill_c = if active { accent.lighten(65%) } else { grey.lighten(30%) }
        let str_c = if active { accent } else { ink.lighten(55%) }
        rect((gx, gy), (gx + cs - 0.03, gy + cs - 0.03), radius: 0.04, fill: fill_c, stroke: 0.55pt + str_c)
        if not active {
          content((gx + (cs - 0.03) / 2, gy + (cs - 0.03) / 2), anchor: "center", tiny(text(fill: ink.lighten(45%))[0]))
        }
      }
    }
    if group4 {
      rect((x0 - 0.03, y0 - 0.03), (x0 + 4 * cs, y0 + 4 * cs), stroke: (paint: warn, thickness: 0.9pt, dash: "dashed"))
      rect((x0 + 4 * cs - 0.01, y0 - 0.03), (x0 + 8 * cs, y0 + 4 * cs), stroke: (paint: warn, thickness: 0.9pt, dash: "dashed"))
    }
  }

  // 面板 1 非结构化逐元素剪枝
  let x1 = 0.0
  rect((x1, 0.0), (x1 + pw, 5.45), radius: 0.12, fill: white, stroke: 0.8pt + ink)
  content((x1 + pw / 2, 5.08), anchor: "center", [*非结构化逐元素剪枝*])
  let m_un = (
    (1, 0, 0, 0, 1, 0, 1, 0),
    (0, 0, 1, 0, 0, 0, 0, 1),
    (1, 1, 0, 0, 0, 1, 0, 0),
    (0, 0, 0, 1, 0, 0, 1, 0),
  )
  draw_grid(x1 + 0.56, 2.72, 0.41, m_un)
  content((x1 + pw / 2, 2.30), anchor: "center", tiny[任意位置独立置零（稀疏比例自由）])
  unit(draw, (x1 + 0.20, 0.24), (x1 + pw - 0.20, 1.92),
    tiny[压缩比上限最高且精度保持最优 \ 非零元坐标不规则且索引开销大 \ 通用稠密矩阵单元难以直接加速],
    bg: grey.lighten(40%), c: ink.lighten(30%), w: 0.65pt)

  // 面板 2 硬件原生 2:4 半结构化剪枝
  let x2 = pw + gap
  rect((x2, 0.0), (x2 + pw, 5.45), radius: 0.12, fill: accent.lighten(95%), stroke: 0.9pt + accent)
  content((x2 + pw / 2, 5.08), anchor: "center", text(fill: accent)[*2 比 4 半结构化剪枝*])
  let m_24 = (
    (0, 1, 1, 0, 1, 0, 1, 0),
    (1, 0, 1, 0, 0, 1, 0, 1),
    (1, 1, 0, 0, 0, 1, 1, 0),
    (0, 1, 0, 1, 1, 0, 0, 1),
  )
  draw_grid(x2 + 0.54, 2.72, 0.41, m_24, group4: true)
  content((x2 + pw / 2, 2.30), anchor: "center", tiny(text(fill: warn)[每连续 4 元素框内保留 2 个非零元]))
  unit(draw, (x2 + 0.20, 0.24), (x2 + pw - 0.20, 1.92),
    tiny[固定五成稀疏配 2 比特紧凑索引 \ 权重体积减半且规整对齐访存 \ 配合稀疏张量核心获 2 倍吞吐],
    new: true, w: 0.75pt)

  // 面板 3 整通道结构化剪枝与物理收缩
  let x3 = 2 * (pw + gap)
  rect((x3, 0.0), (x3 + pw, 5.45), radius: 0.12, fill: white, stroke: 0.8pt + ok_col)
  content((x3 + pw / 2, 5.08), anchor: "center", text(fill: ok_col)[*整通道结构化剪枝*])
  let m_st = (
    (0, 1, 1, 0, 0, 1, 0, 1),
    (0, 1, 1, 0, 0, 1, 0, 1),
    (0, 1, 1, 0, 0, 1, 0, 1),
    (0, 1, 1, 0, 0, 1, 0, 1),
  )
  draw_grid(x3 + 0.18, 2.90, 0.31, m_st)
  line((x3 + 2.72, 3.52), (x3 + 3.08, 3.52), stroke: 0.9pt + ok_col, mark: arrow(ok_col))
  // 收缩后的 4x4 稠密小矩阵
  for r in range(4) {
    for c in range(4) {
      let gx = x3 + 3.14 + c * 0.26
      let gy = 3.00 + (3 - r) * 0.26
      rect((gx, gy), (gx + 0.23, gy + 0.23), radius: 0.03, fill: ok_col.lighten(70%), stroke: 0.55pt + ok_col)
    }
  }
  content((x3 + pw / 2, 2.30), anchor: "center", tiny(text(fill: ok_col)[整列剔除后直接收缩为稠密小矩阵]))
  unit(draw, (x3 + 0.20, 0.24), (x3 + pw - 0.20, 1.92),
    tiny[按整通道或注意力头成组裁剪 \ 无需特殊稀疏硬件或索引解码 \ 任意通用处理器直获实测加速],
    bg: ok_col.lighten(92%), c: ok_col, w: 0.75pt)
})
