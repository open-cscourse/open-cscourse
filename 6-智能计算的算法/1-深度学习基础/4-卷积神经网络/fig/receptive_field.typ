// 6.1.4 全连接对比局部感受野权重共享与两层 3x3 小核堆叠感受野扩张示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左面板：全连接展平映射对比卷积局部连接与权重共享
  rect((0, 0.10), (6.75, 5.65), radius: 0.12, fill: white, stroke: 0.8pt + ink)
  content((3.38, 5.33), anchor: "center", [*全连接稠密映射对比卷积局部权重共享*])

  // 左上：全连接层
  rect((0.20, 3.00), (6.55, 5.00), radius: 0.10, fill: warn.lighten(95%), stroke: 0.65pt + warn)
  let fc_in_y = (4.68, 4.32, 3.96, 3.60, 3.24)
  let fc_out_y = (4.50, 4.00, 3.50)
  for iy in fc_in_y {
    for oy in fc_out_y {
      line((0.88, iy), (2.62, oy), stroke: 0.45pt + warn.lighten(35%))
    }
  }
  for iy in fc_in_y {
    circle((0.88, iy), radius: 0.12, fill: white, stroke: 0.7pt + ink)
  }
  for oy in fc_out_y {
    circle((2.62, oy), radius: 0.13, fill: warn.lighten(80%), stroke: 0.7pt + warn)
  }
  unit(draw, (3.15, 3.20), (6.36, 4.80),
    tiny[全连接层展平输入像素 \ 每对输入输出独占权重 \ 参数随分辨率急剧膨胀 \ 破坏二维空间邻域拓扑],
    bg: white, c: warn, w: 0.65pt)

  // 左下：二维卷积滑动窗口与权重共享
  rect((0.20, 0.30), (6.55, 2.78), radius: 0.10, fill: accent.lighten(95%), stroke: 0.65pt + accent)
  let cs = 0.35
  let gx0 = 0.44
  let gy0 = 0.74
  for r in range(4) {
    for c in range(4) {
      rect((gx0 + c * cs, gy0 + r * cs), (gx0 + (c + 1) * cs, gy0 + (r + 1) * cs),
        fill: white, stroke: 0.5pt + ink.lighten(35%))
    }
  }
  rect((gx0, gy0 + 2 * cs), (gx0 + 2 * cs, gy0 + 4 * cs),
    fill: accent.lighten(75%), stroke: 1.1pt + accent)
  rect((gx0 + 2 * cs, gy0), (gx0 + 4 * cs, gy0 + 2 * cs),
    fill: ok_col.lighten(78%), stroke: 1.1pt + ok_col)

  let ox0 = 2.36
  let oy0 = 0.91
  for r in range(3) {
    for c in range(3) {
      let fc = if (r == 2 and c == 0) { accent.lighten(70%) } else if (r == 0 and c == 2) { ok_col.lighten(75%) } else { white }
      rect((ox0 + c * cs, oy0 + r * cs), (ox0 + (c + 1) * cs, oy0 + (r + 1) * cs),
        fill: fc, stroke: 0.55pt + ink)
    }
  }
  line((gx0 + 2 * cs, gy0 + 3.2 * cs), (ox0, oy0 + 2.5 * cs), stroke: 0.8pt + accent, mark: arrow(accent))
  line((gx0 + 4 * cs, gy0 + 0.8 * cs), (ox0 + 2 * cs, oy0 + 0.5 * cs), stroke: 0.8pt + ok_col, mark: arrow(ok_col))
  content((2.08, 2.34), anchor: "center", tiny(text(fill: accent)[*同核 $W$*]))
  content((1.14, 0.48), anchor: "center", tiny[输入特征图])
  content((2.88, 0.48), anchor: "center", tiny[输出特征图])

  unit(draw, (3.64, 0.56), (6.36, 2.52),
    tiny[局部感受野截取邻域 \ 全图滑动共享同一核 $W$ \ 参数量与图像尺寸解耦 \ 具备空间平移等变特性],
    bg: white, c: accent, w: 0.65pt)

  // 右面板：两层 3x3 小核堆叠等价覆盖 5x5 有效感受野
  rect((7.05, 0.10), (13.90, 5.65), radius: 0.12, fill: white, stroke: 0.8pt + ink)
  content((10.48, 5.33), anchor: "center", [*两层 $3 times 3$ 小核堆叠扩张为 $5 times 5$ 感受野*])

  let s = 0.35
  let x0 = 7.42
  let y0 = 2.50
  for r in range(5) {
    for c in range(5) {
      let inner = (r >= 1 and r <= 3 and c >= 1 and c <= 3)
      let fc = if inner { accent.lighten(72%) } else { accent.lighten(88%) }
      rect((x0 + c * s, y0 + r * s), (x0 + (c + 1) * s, y0 + (r + 1) * s),
        fill: fc, stroke: 0.55pt + accent)
    }
  }
  content((x0 + 2.5 * s, 4.58), anchor: "center", tiny[*输入层 $5 times 5$ 邻域*])

  let x1 = 10.16
  let y1 = 2.85
  for r in range(3) {
    for c in range(3) {
      rect((x1 + c * s, y1 + r * s), (x1 + (c + 1) * s, y1 + (r + 1) * s),
        fill: accent.lighten(62%), stroke: 0.65pt + accent)
    }
  }
  content((x1 + 1.5 * s, 4.58), anchor: "center", tiny[*第 1 层 $3 times 3$*])

  line((x0 + 5 * s, y0 + 5 * s), (x1, y1 + 3 * s), stroke: (paint: accent, thickness: 0.55pt, dash: "dashed"))
  line((x0 + 5 * s, y0), (x1, y1), stroke: (paint: accent, thickness: 0.55pt, dash: "dashed"))
  line((x0 + 5 * s + 0.10, 3.38), (x1 - 0.10, 3.38), stroke: 0.85pt + accent, mark: arrow(accent))
  content(((x0 + 5 * s + x1) / 2, 3.68), anchor: "center", tiny[$3 times 3$ 核])

  let x2 = 12.38
  let y2 = 3.20
  rect((x2, y2), (x2 + 0.42, y2 + 0.42), fill: accent, stroke: 0.8pt + ink)
  content((x2 + 0.21, y2 + 0.21), anchor: "center", tiny(text(fill: white)[*$y$*]))
  content((x2 + 0.21, 4.58), anchor: "center", tiny[*第 2 层 $1 times 1$*])

  line((x1 + 3 * s, y1 + 3 * s), (x2, y2 + 0.42), stroke: (paint: accent, thickness: 0.55pt, dash: "dashed"))
  line((x1 + 3 * s, y1), (x2, y2), stroke: (paint: accent, thickness: 0.55pt, dash: "dashed"))
  line((x1 + 3 * s + 0.10, 3.38), (x2 - 0.10, 3.38), stroke: 0.85pt + accent, mark: arrow(accent))
  content(((x1 + 3 * s + x2) / 2, 3.68), anchor: "center", tiny[$3 times 3$ 核])

  unit(draw, (7.28, 0.32), (13.68, 2.02),
    align(center)[#tiny[*覆盖同等 $5 times 5$ 有效感受野（输入输出通道均为 $C$）*] \
      #v(2pt)
      #tiny[单层 $5 times 5$ 大核需 $25 C^2$ 参数，仅含 $1$ 次非线性激活] \
      #tiny[两层 $3 times 3$ 堆叠仅需 $18 C^2$ 参数（省 $28%$）并含 $2$ 次激活]],
    new: true, w: 0.75pt)
})
