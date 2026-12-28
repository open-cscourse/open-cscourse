// 5.2.1 阿姆达尔定律、古斯塔夫森定律与冈瑟通用扩展性定律曲线对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  let ox = 0.95
  let oy = 0.75
  let pw = 6.88   // P in [0, 64]
  let ph = 5.00   // C in [0, 32]
  let px(p) = ox + (p / 64.0) * pw
  let py(c) = oy + (c / 32.0) * ph

  // 网格线
  for p in (16, 32, 48, 64) {
    line((px(p), oy), (px(p), oy + ph), stroke: (paint: grey.darken(10%), thickness: 0.5pt))
    content((px(p), oy - 0.24), anchor: "center", tiny[#p])
  }
  content((ox, oy - 0.24), anchor: "center", tiny[0])
  for c in (8, 16, 24, 32) {
    line((ox, py(c)), (ox + pw, py(c)), stroke: (paint: grey.darken(10%), thickness: 0.5pt))
    content((ox - 0.18, py(c)), anchor: "east", tiny[#c])
  }
  content((ox - 0.18, oy), anchor: "east", tiny[0])

  // 坐标轴
  line((ox, oy), (ox + pw + 0.24, oy), stroke: 0.85pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ph + 0.24), stroke: 0.85pt + ink, mark: arrow(ink))
  content((ox + pw / 2, 0.16), anchor: "center", small[处理器或并发线程数 $P$])
  content((ox + 0.10, oy + ph + 0.36), anchor: "west", small[加速比或相对吞吐 $C(P)$])

  // 1. 理想线性 C = P
  line((px(1), py(1)), (px(32), py(32)), stroke: (paint: ink.lighten(45%), thickness: 0.8pt, dash: "dashed"))
  content((px(24.5), py(27.8)), anchor: "east", tiny(text(fill: ink.lighten(20%))[理想线性 $P$]))

  // 2. 古斯塔夫森定律 (f' = 0.95)
  line((px(1), py(1.0)), (px(33.63), py(32.0)), stroke: 1.1pt + okcol)
  content((px(34.3), py(30.4)), anchor: "west", tiny(text(fill: okcol)[*古斯塔夫森* ($f' = 0.95$)]))

  // 3. 阿姆达尔定律 (f = 0.96, 串行 0.04, 上限 25)
  let amd_pts = ()
  for k in range(1, 65) {
    let c = 1.0 / (0.04 + 0.96 / k)
    amd_pts.push((px(k), py(c)))
  }
  line(..amd_pts, stroke: 1.15pt + accent)
  line((ox, py(25.0)), (ox + pw, py(25.0)), stroke: (paint: accent, thickness: 0.6pt, dash: "dotted"))
  content((px(63), py(23.4)), anchor: "east", tiny(text(fill: accent)[*阿姆达尔* ($1 - f = 0.04$，上限 $25$)]))
  content((px(63), py(19.7)), anchor: "east", tiny(text(fill: accent)[$C(64) = 18.18$]))

  // 4. 冈瑟 USL (alpha = 0.04, beta = 0.00375)
  let usl_pts = ()
  for k in range(1, 65) {
    let c = k / (1.0 + 0.04 * (k - 1.0) + 0.00375 * k * (k - 1.0))
    usl_pts.push((px(k), py(c)))
  }
  line(..usl_pts, stroke: 1.25pt + warn)
  circle((px(16), py(6.40)), radius: 0.09, fill: warn, stroke: none)
  line((px(16), oy), (px(16), py(6.40)), stroke: (paint: warn, thickness: 0.6pt, dash: "dashed"))
  content((px(17.5), py(8.2)), anchor: "west", tiny(text(fill: warn)[*冈瑟 USL 峰值* $P^* = 16, C = 6.40$]))
  content((px(63), py(5.5)), anchor: "east", tiny(text(fill: warn)[一致性倒退 $C(64) = 3.43$]))

  // 右侧三定律机理对照卡片 x in [8.40, 13.85] (每框高 1.82 cm，留足上下边距)
  let rx1 = 8.40
  let rx2 = 13.85

  unit(draw, (rx1, 4.38), (rx2, 6.18),
    align(center)[#text(fill: okcol)[*古斯塔夫森弱扩展（固定时间）*] \ #v(1.5pt)
      #tiny[问题规模随 $P$ 同比例放大 \ $S_"scaled" (P) = (1 - f') + P f'$ \ 适用大批次训练与高分辨率仿真]],
    bg: okcol.lighten(92%), c: okcol, w: 0.8pt)

  unit(draw, (rx1, 2.34), (rx2, 4.20),
    align(center)[#text(fill: accent)[*阿姆达尔强扩展（固定问题规模）*] \ #v(1.5pt)
      #tiny[仅计入不可并行比例 $1 - f$ \ $S(P) = 1 / ((1 - f) + f / P) <= 1 / (1 - f)$ \ 吞吐单调递增并渐近贴合天花板]],
    new: true, w: 0.8pt)

  unit(draw, (rx1, 0.20), (rx2, 2.16),
    align(center)[#text(fill: warn)[*冈瑟通用扩展性定律（USL）*] \ #v(1.5pt)
      #tiny[分离串行争用 $alpha$ 与一致性串扰 $beta$ \ 核间缓存失效令分母按 $beta P^2$ 增长 \ 越过 $P^* = sqrt((1 - alpha) / beta)$ 后见顶回落]],
    bg: warn.lighten(92%), c: warn, w: 0.8pt)
})
