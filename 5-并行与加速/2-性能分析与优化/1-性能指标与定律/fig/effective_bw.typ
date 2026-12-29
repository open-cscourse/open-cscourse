// 5.2.1 霍克尼半带宽消息长度饱和曲线与缓存行粒度及协议流量放大。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  let ox = 1.2
  let oy = 1.0
  let pw = 7.6    // B / B_half in [0, 10]
  let ph = 5.4    // ratio in [0, 1.0]
  let px(u) = ox + (u / 10.0) * pw
  let py(r) = oy + r * ph

  for u in (1, 3, 5, 7, 9) {
    line((px(u), oy), (px(u), oy + ph), stroke: (paint: grey.darken(8%), thickness: 0.5pt))
    content((px(u), oy - 0.30), anchor: "center", tiny[#(str(u) + "x")])
  }
  content((ox, oy - 0.30), anchor: "center", tiny[0])
  for (r, lab) in ((0.25, [25%]), (0.50, [50%]), (0.75, [75%]), (0.90, [90%]), (1.00, [100%])) {
    line((ox, py(r)), (ox + pw, py(r)), stroke: (paint: grey.darken(8%), thickness: 0.5pt, dash: if r == 1.0 { "dashed" } else { "solid" }))
    content((ox - 0.18, py(r)), anchor: "east", tiny[#lab])
  }

  line((ox, oy), (ox + pw + 0.26, oy), stroke: 0.85pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ph + 0.26), stroke: 0.85pt + ink, mark: arrow(ink))
  content((ox + pw / 2, 0.22), anchor: "center", small[载荷与半带宽长度比 $B / B_(1 \/ 2)$])
  content((ox + 0.08, oy + ph + 0.42), anchor: "west", small[有效带宽占比 $"BW"_"eff" / "BW"_"peak"$])

  let pts = ()
  for i in range(0, 101) {
    let u = i * 0.1
    let r = u / (u + 1.0)
    pts.push((px(u), py(r)))
  }
  line(..pts, stroke: 1.3pt + accent)

  circle((px(1.0), py(0.50)), radius: 0.11, fill: bad, stroke: none)
  line((px(1.0), oy), (px(1.0), py(0.50)), stroke: (paint: bad, thickness: 0.65pt, dash: "dashed"))
  content((px(1.3), py(0.42)), anchor: "west", tiny(text(fill: bad)[半带宽点 $B_(1 \/ 2) = T_0 dot "BW"_"peak"$]))

  circle((px(9.0), py(0.90)), radius: 0.11, fill: okcol, stroke: none)
  line((px(9.0), oy), (px(9.0), py(0.90)), stroke: (paint: okcol, thickness: 0.65pt, dash: "dashed"))
  content((px(8.7), py(0.78)), anchor: "east", tiny(text(fill: okcol)[$9 B_(1 \/ 2)$ 达九成峰值]))

  // 右侧：缓存行粒度与协议封装流量放大 (x in 9.8..17.4)
  let rx1 = 9.8
  let rx2 = 17.4

  rect((rx1, 3.8), (rx2, 6.5), radius: 0.12, fill: white, stroke: 0.8pt + ink)
  content(((rx1 + rx2) / 2, 6.08), anchor: "center", tiny[64 B 缓存行稀疏读取粒度放大])
  let cw = (rx2 - rx1 - 0.6) / 8.0
  for j in range(8) {
    let cx = rx1 + 0.3 + j * cw
    let hit = (j == 2)
    boxnode(draw, (cx, 4.78), (cx + cw - 0.06, 5.58),
      tiny(if hit { [8B] } else { [废] }),
      bg: if hit { okcol.lighten(70%) } else { bad.lighten(88%) },
      c: if hit { okcol } else { bad.lighten(25%) }, r: 0.05)
  }
  content(((rx1 + rx2) / 2, 4.25), anchor: "center", tiny[仅用 8 B 仍搬整行，有效带宽跌至 $12.5%$])

  rect((rx1, 0.7), (rx2, 3.4), radius: 0.12, fill: white, stroke: 0.8pt + ink)
  content(((rx1 + rx2) / 2, 2.98), anchor: "center", tiny[总线协议帧封装与校验位开销])
  boxnode(draw, (rx1 + 0.3, 1.68), (rx1 + 1.9, 2.48), tiny[包头], bg: gold.lighten(78%), c: gold, r: 0.05)
  boxnode(draw, (rx1 + 2.0, 1.68), (rx1 + 5.5, 2.48), tiny[有效载荷 $B$], bg: accent.lighten(78%), c: accent, r: 0.05)
  boxnode(draw, (rx1 + 5.6, 1.68), (rx2 - 0.3, 2.48), tiny[CRC/ECC], bg: gold.lighten(78%), c: gold, r: 0.05)
  content(((rx1 + rx2) / 2, 1.15), anchor: "center", tiny[合并连续大批次方可摊薄启动延迟与包头])
})
