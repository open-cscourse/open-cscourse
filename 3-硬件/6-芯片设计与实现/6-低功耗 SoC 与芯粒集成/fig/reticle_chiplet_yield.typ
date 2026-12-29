#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left panel: Monolithic reticle die vs segmented chiplets
  rect((0, 0), (8.2, 7.4), radius: 0.15, fill: grey, stroke: 0.75pt + ink.lighten(40%))
  content((4.1, 7.00), anchor: "center", [858 mm² 掩膜视场上限与切分容错])

  // Monolithic large die
  rect((0.4, 3.85), (3.8, 6.45), radius: 0.10, fill: bad.lighten(90%), stroke: 0.9pt + bad)
  content((2.1, 5.55), anchor: "center", small(text(fill: bad)[单颗巨型裸片]))
  content((2.1, 4.90), anchor: "center", tiny[~800 mm² 整片报废])
  content((1.1, 6.05), anchor: "center", text(fill: bad, size: 9.5pt)[×])
  content((3.1, 4.30), anchor: "center", text(fill: bad, size: 9.5pt)[×])

  // 4 Chiplets
  for (ix, iy, is_bad) in ((0, 1, true), (1, 1, false), (0, 0, false), (1, 0, true)) {
    let x1 = 4.35 + ix * 1.80
    let y1 = 3.85 + iy * 1.35
    rect((x1, y1), (x1 + 1.65, y1 + 1.22), radius: 0.08,
      fill: if is_bad { bad.lighten(90%) } else { okcol.lighten(88%) },
      stroke: 0.85pt + (if is_bad { bad } else { okcol }))
    content((x1 + 0.82, y1 + 0.61), anchor: "center",
      tiny(if is_bad { text(fill: bad)[× 淘汰] } else { text(fill: okcol)[完好芯粒] }))
  }

  box_node(draw, (0.4, 0.40), (7.8, 3.35),
    small[切分隔离晶圆随机缺陷\
      #tiny[逼近 26 mm × 33 mm = 858 mm² 光刻上限的大裸片\
      遇单点缺陷即全损；拆为 4 颗 200 mm² 小芯粒后\
      仅丢弃受污单粒，大幅压低有效硅片制造成本]],
    bg: white, c: ink)

  // Right panel: Yield vs Silicon Area curve
  rect((8.6, 0), (17.6, 7.4), radius: 0.15, fill: grey, stroke: 0.75pt + ink.lighten(40%))
  content((13.1, 7.00), anchor: "center", [系统总硅面积与晶圆良率曲线])

  rect((8.95, 0.40), (17.25, 6.55), radius: 0.12, fill: white, stroke: 0.75pt + ink.lighten(30%))

  let x0 = 10.15
  let y0 = 1.35
  let map_y(a, y) = (x0 + a / 900.0 * 6.35, y0 + y / 100.0 * 4.40)

  line((x0, y0), (x0 + 6.65, y0), stroke: 0.8pt + ink, mark: arrow(ink))
  line((x0, y0), (x0, y0 + 4.70), stroke: 0.8pt + ink, mark: arrow(ink))
  content((x0 + 3.30, 0.70), anchor: "center", tiny[总硅面积（mm²）])
  content((x0 - 0.52, y0 + 4.70), anchor: "center", tiny[良率])

  for (a, lbl) in ((200, [200]), (400, [400]), (600, [600]), (858, [858])) {
    let px = map_y(a, 0).at(0)
    line((px, y0 - 0.08), (px, y0 + 0.08), stroke: 0.65pt + ink)
    content((px, y0 - 0.32), anchor: "center", tiny(lbl))
  }
  for (yv, lbl) in ((25, [25%]), (50, [50%]), (75, [75%]), (100, [100%])) {
    let py = map_y(0, yv).at(1)
    line((x0 - 0.08, py), (x0 + 0.08, py), stroke: 0.65pt + ink)
    content((x0 - 0.52, py), anchor: "center", tiny(lbl))
  }

  let xr = map_y(858, 0).at(0)
  line((xr, y0), (xr, y0 + 4.45), stroke: (paint: bad, thickness: 0.75pt, dash: "dotted"))
  content((xr - 0.10, y0 + 4.25), anchor: "east", tiny(text(fill: bad)[视场上限]))

  // Chiplet per-die yield flat high curve (~200 mm2 unit die -> ~74%)
  line(map_y(100, 84), map_y(200, 74), map_y(858, 74),
    stroke: 1.45pt + okcol)
  content(map_y(310, 80), anchor: "west", tiny(text(fill: okcol)[多芯粒单粒高良率（~74%）]))

  // Monolithic die yield steep drop curve
  line(
    map_y(100, 84), map_y(200, 71), map_y(400, 49),
    map_y(600, 34), map_y(800, 23), map_y(858, 20),
    stroke: 1.45pt + bad,
  )
  content(map_y(380, 37), anchor: "west", tiny(text(fill: bad)[单颗大裸片良率陡降]))
})
