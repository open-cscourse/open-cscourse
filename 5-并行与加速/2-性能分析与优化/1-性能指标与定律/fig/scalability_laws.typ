// 5.2.1 阿姆达尔强扩展、古斯塔夫森弱扩展与冈瑟通用扩展性定律曲线对比。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  let ox = 1.2
  let oy = 0.95
  let pw = 10.2   // P in [0, 64]
  let ph = 5.0    // C in [0, 32]
  let px(p) = ox + (p / 64.0) * pw
  let py(c) = oy + (c / 32.0) * ph

  for p in (16, 32, 48, 64) {
    line((px(p), oy), (px(p), oy + ph), stroke: (paint: grey.darken(8%), thickness: 0.5pt))
    content((px(p), oy - 0.30), anchor: "center", tiny[#p])
  }
  content((ox, oy - 0.30), anchor: "center", tiny[0])
  for c in (8, 16, 24, 32) {
    line((ox, py(c)), (ox + pw, py(c)), stroke: (paint: grey.darken(8%), thickness: 0.5pt))
    content((ox - 0.22, py(c)), anchor: "east", tiny[#c])
  }
  content((ox - 0.22, oy), anchor: "east", tiny[0])

  line((ox, oy), (ox + pw + 0.30, oy), stroke: 0.85pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ph + 0.30), stroke: 0.85pt + ink, mark: arrow(ink))
  content((ox + pw / 2, 0.22), anchor: "center", small[处理器或并发线程数 $P$])
  content((ox + 0.12, oy + ph + 0.42), anchor: "west", small[加速比或相对吞吐 $C(P)$])

  // 1. 理想线性 C = P
  line((px(1), py(1)), (px(32), py(32)), stroke: (paint: muted.lighten(25%), thickness: 0.8pt, dash: "dashed"))
  content((px(24), py(27.2)), anchor: "east", tiny(text(fill: muted)[理想线性 $C = P$]))

  // 2. 古斯塔夫森弱扩展 (f' = 0.95)
  line((px(1), py(1.0)), (px(33.63), py(32.0)), stroke: 1.2pt + okcol)
  content((px(34.5), py(30.4)), anchor: "west", tiny(text(fill: okcol)[古斯塔夫森弱扩展（$f' = 0.95$）]))

  // 3. 阿姆达尔强扩展 (f = 0.96, 上界 25)
  let amd_pts = ()
  for k in range(1, 65) {
    let c = 1.0 / (0.04 + 0.96 / k)
    amd_pts.push((px(k), py(c)))
  }
  line(..amd_pts, stroke: 1.2pt + accent)
  line((ox, py(25.0)), (ox + pw, py(25.0)), stroke: (paint: accent, thickness: 0.65pt, dash: "dotted"))
  content((px(63), py(26.3)), anchor: "east", tiny(text(fill: accent)[串行占比 $0.04$ 渐近上限 $25$ 倍]))
  content((px(63), py(19.6)), anchor: "east", tiny(text(fill: accent)[阿姆达尔 $S(64) = 18.18$]))

  // 4. 冈瑟通用扩展性定律 (alpha = 0.04, beta = 0.00375)
  let usl_pts = ()
  for k in range(1, 65) {
    let c = k / (1.0 + 0.04 * (k - 1.0) + 0.00375 * k * (k - 1.0))
    usl_pts.push((px(k), py(c)))
  }
  line(..usl_pts, stroke: 1.3pt + bad)
  circle((px(16), py(6.40)), radius: 0.11, fill: bad, stroke: none)
  line((px(16), oy), (px(16), py(6.40)), stroke: (paint: bad, thickness: 0.65pt, dash: "dashed"))
  content((px(17.2), py(8.1)), anchor: "west", tiny(text(fill: bad)[冈瑟峰值 $P^* = 16, C = 6.40$]))
  content((px(63), py(5.3)), anchor: "east", tiny(text(fill: bad)[一致性倒退 $C(64) = 3.43$]))

  // 右侧简洁公式对照栏
  boxnode(draw, (12.1, 4.25), (17.3, 5.95),
    [#tiny(text(fill: okcol)[古斯塔夫森等时间弱扩展]) \
     #tiny[$S_"scaled" = (1 - f') + P f'$]],
    bg: okcol.lighten(92%), c: okcol)

  boxnode(draw, (12.1, 2.35), (17.3, 4.05),
    [#tiny(text(fill: accent)[阿姆达尔固定负载强扩展]) \
     #tiny[$S(P) = 1 / ((1 - f) + f \/ P)$]],
    bg: accent.lighten(92%), c: accent)

  boxnode(draw, (12.1, 0.45), (17.3, 2.15),
    [#tiny(text(fill: bad)[冈瑟通用扩展性定律 USL]) \
     #tiny[$P^* = sqrt((1 - alpha) \/ beta)$ 后回落]],
    bg: bad.lighten(92%), c: bad)
})
