#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left panel: Multi-level clock gating & DVFS
  rect((0, 0), (6.8, 7.5), radius: 0.15, fill: grey, stroke: 0.75pt + ink.lighten(40%))
  content((3.4, 7.10), anchor: "center", [多级时钟门控与 DVFS])

  box_node(draw, (0.35, 5.20), (6.45, 6.65),
    small[多级集成门控时钟 ICG\ #tiny[根门控 + 局部门控逐拍停钟（α → 0）]],
    bg: white, c: accent)

  line((3.4, 5.20), (3.4, 4.72), stroke: 0.8pt + accent, mark: arrow(accent))

  box_node(draw, (0.35, 3.15), (6.45, 4.70),
    small[动态调频调压 DVFS\ #tiny[动态能耗随 VDD 平方律显著下降\ 升频先升压，降频先降频]],
    bg: accent.lighten(90%), c: accent)

  line((3.4, 3.15), (3.4, 2.67), stroke: 0.8pt + okcol, mark: arrow(okcol))

  box_node(draw, (0.35, 0.35), (6.45, 2.65),
    small[低压存储稳健配套\ #tiny[6T SRAM 低压静态噪声容限萎缩\ 改用 8T 读写分离或负位线辅助]],
    bg: okcol.lighten(91%), c: okcol)

  // Right panel: CMOS NTC Minimum Energy Point curve
  rect((7.2, 0), (17.6, 7.5), radius: 0.15, fill: grey, stroke: 0.75pt + ink.lighten(40%))
  content((12.4, 7.10), anchor: "center", [供电电压缩放与近阈值最低能量点])

  rect((7.55, 0.35), (17.25, 6.65), radius: 0.12, fill: white, stroke: 0.75pt + ink.lighten(30%))

  let x0 = 8.80
  let y0 = 1.30
  let map_pt(v, e) = (x0 + (v - 0.28) / 0.64 * 7.60, y0 + e / 110.0 * 4.50)

  line((x0, y0), (x0 + 7.95, y0), stroke: 0.8pt + ink, mark: arrow(ink))
  line((x0, y0), (x0, y0 + 4.85), stroke: 0.8pt + ink, mark: arrow(ink))
  content((x0 + 3.95, 0.68), anchor: "center", tiny[供电电压 VDD（V）])
  content((x0 - 0.55, y0 + 4.85), anchor: "center", tiny[pJ])

  for (v, lbl) in ((0.30, [0.3]), (0.40, [0.4]), (0.60, [0.6]), (0.90, [0.9])) {
    let px = map_pt(v, 0).at(0)
    line((px, y0 - 0.08), (px, y0 + 0.08), stroke: 0.65pt + ink)
    content((px, y0 - 0.32), anchor: "center", tiny(lbl))
  }
  for (e, lbl) in ((25, [25]), (50, [50]), (100, [100])) {
    let py = map_pt(0.28, e).at(1)
    line((x0 - 0.08, py), (x0 + 0.08, py), stroke: 0.65pt + ink)
    content((x0 - 0.48, py), anchor: "center", tiny(lbl))
  }

  let x_vth = map_pt(0.35, 0).at(0)
  line((x_vth, y0), (x_vth, y0 + 4.35), stroke: (paint: ink.lighten(35%), thickness: 0.7pt, dash: "dotted"))
  content((x_vth + 0.12, y0 + 4.50), anchor: "west", tiny[Vth = 0.35 V])

  line(
    map_pt(0.30, 10.80), map_pt(0.35, 14.70), map_pt(0.40, 19.20),
    map_pt(0.45, 24.30), map_pt(0.50, 30.00), map_pt(0.60, 43.20),
    map_pt(0.75, 67.50), map_pt(0.90, 97.20),
    stroke: (paint: accent, thickness: 1.1pt, dash: "dashed"),
  )
  content(map_pt(0.73, 46.0), anchor: "west", tiny(text(fill: accent)[动态能量]))

  line(
    map_pt(0.30, 39.88), map_pt(0.35, 13.86), map_pt(0.40, 6.75),
    map_pt(0.45, 4.58), map_pt(0.50, 3.82), map_pt(0.60, 3.55),
    map_pt(0.75, 4.20), map_pt(0.90, 5.58),
    stroke: (paint: bad, thickness: 1.1pt, dash: "dashed"),
  )
  content(map_pt(0.46, 11.0), anchor: "west", tiny(text(fill: bad)[漏电积分]))

  line(
    map_pt(0.30, 50.68), map_pt(0.35, 28.56), map_pt(0.40, 25.95),
    map_pt(0.45, 28.88), map_pt(0.50, 33.82), map_pt(0.60, 46.75),
    map_pt(0.75, 71.70), map_pt(0.90, 102.78),
    stroke: 1.5pt + okcol,
  )
  let p_mep = map_pt(0.40, 25.95)
  circle(p_mep, radius: 0.13, fill: okcol, stroke: 0.8pt + white)
  line((p_mep.at(0), p_mep.at(1) + 0.15), (p_mep.at(0) + 0.35, p_mep.at(1) + 1.45), stroke: 0.7pt + okcol)
  content((p_mep.at(0) + 0.42, p_mep.at(1) + 1.55), anchor: "west",
    tiny(text(fill: okcol)[最低点 MEP（0.40 V, 25.95 pJ，省能 74.8%）]))
})
