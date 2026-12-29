// 全连接参数膨胀对比二维滑动卷积核局部连接与空间权值共享。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左框：全连接展平稠密映射
  rect((0, 0), (8.2, 6.2), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content((4.1, 5.75), anchor: "center", small[全连接层展平稠密映射])

  let in_y = (4.85, 4.30, 3.75, 3.20, 2.65)
  let out_y = (4.55, 3.75, 2.95)
  for iy in in_y {
    for oy in out_y {
      line((1.35, iy), (3.45, oy), stroke: 0.5pt + bad.lighten(30%))
    }
  }
  for iy in in_y {
    circle((1.35, iy), radius: 0.16, fill: white, stroke: 0.75pt + ink)
  }
  for oy in out_y {
    circle((3.45, oy), radius: 0.18, fill: bad.lighten(82%), stroke: 0.8pt + bad)
  }
  content((1.35, 2.15), anchor: "center", tiny[展平像素])
  content((3.45, 2.15), anchor: "center", tiny[隐藏单元])

  unit(draw, (4.20, 2.40), (7.85, 5.10),
    tiny[$1024 times 1024 times 3$ 图像 \ 接 $1024$ 单元单层需 \ $3.22 times 10^9$ 独立参数],
    bg: bad.lighten(93%), c: bad, w: 0.7pt)

  unit(draw, (0.35, 0.35), (7.85, 1.65),
    tiny[抹去二维邻域拓扑，目标平移后原位置权重失效],
    bg: grey.lighten(35%), c: bad, w: 0.65pt)

  // 右框：二维滑动卷积局部连接与权值共享
  rect((8.8, 0), (17.4, 6.2), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content((13.1, 5.75), anchor: "center", small[二维卷积局部连接与权值共享])

  let cs = 0.52
  let gx = 9.25
  let gy = 2.65
  for r in range(4) {
    for c in range(4) {
      rect((gx + c * cs, gy + r * cs), (gx + (c + 1) * cs, gy + (r + 1) * cs),
        fill: white, stroke: 0.5pt + ink.lighten(35%))
    }
  }
  rect((gx, gy + 2 * cs), (gx + 2 * cs, gy + 4 * cs),
    fill: accent.lighten(75%), stroke: 1.1pt + accent)
  rect((gx + 2 * cs, gy), (gx + 4 * cs, gy + 2 * cs),
    fill: ok_col.lighten(78%), stroke: 1.1pt + ok_col)
  content((gx + 2 * cs, 2.15), anchor: "center", tiny[输入特征图])

  let ox = 12.25
  let oy = 2.91
  for r in range(3) {
    for c in range(3) {
      let fc = if (r == 2 and c == 0) { accent.lighten(70%) } else if (r == 0 and c == 2) { ok_col.lighten(75%) } else { white }
      rect((ox + c * cs, oy + r * cs), (ox + (c + 1) * cs, oy + (r + 1) * cs),
        fill: fc, stroke: 0.55pt + ink)
    }
  }
  content((ox + 1.5 * cs, 2.15), anchor: "center", tiny[输出特征图])

  line((gx + 2 * cs, gy + 3.2 * cs), (ox, oy + 2.5 * cs), stroke: 0.8pt + accent, mark: arrow(accent))
  line((gx + 4 * cs, gy + 0.8 * cs), (ox + 2 * cs, oy + 0.5 * cs), stroke: 0.8pt + ok_col, mark: arrow(ok_col))
  content((11.78, 4.98), anchor: "center", tiny(text(fill: accent)[共享核 $W$]))

  unit(draw, (14.15, 2.40), (17.05, 5.10),
    tiny[仅连接 $K times K$ 邻域 \ 全图复用同一核 $W$ \ 参数与分辨率解耦],
    new: true, w: 0.7pt)

  unit(draw, (9.15, 0.35), (17.05, 1.65),
    tiny[平移等变性：$cal(F)(T_(Delta y, Delta x)(X)) = T_(Delta y, Delta x)(cal(F)(X))$],
    new: true, w: 0.7pt)
})
