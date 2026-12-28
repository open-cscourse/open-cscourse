// 5.2.1 有效带宽半带宽拐点曲线与访问粒度及协议开销放大示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  let ox = 0.95
  let oy = 0.85
  let pw = 5.90   // x = B / B_half in [0, 10]
  let ph = 4.30   // ratio in [0, 1.0]
  let px(u) = ox + (u / 10.0) * pw
  let py(r) = oy + r * ph

  for u in (1, 3, 5, 7, 9) {
    line((px(u), oy), (px(u), oy + ph), stroke: (paint: grey.darken(10%), thickness: 0.5pt))
    content((px(u), oy - 0.24), anchor: "center", tiny[#(str(u) + "x")])
  }
  content((ox, oy - 0.24), anchor: "center", tiny[0])
  for (r, lab) in ((0.25, [25%]), (0.50, [50%]), (0.75, [75%]), (0.90, [90%]), (1.00, [100%])) {
    line((ox, py(r)), (ox + pw, py(r)), stroke: (paint: grey.darken(10%), thickness: 0.5pt, dash: if r == 1.0 { "dashed" } else { "solid" }))
    content((ox - 0.14, py(r)), anchor: "east", tiny[#lab])
  }

  line((ox, oy), (ox + pw + 0.22, oy), stroke: 0.85pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ph + 0.22), stroke: 0.85pt + ink, mark: arrow(ink))
  content((ox + pw / 2, 0.24), anchor: "center", small[消息长度与半带宽长度比值 $B / B_(1\/2)$])
  content((ox + 0.05, oy + ph + 0.38), anchor: "west", small[有效带宽占峰值比 $("BW"_"eff") / ("BW"_"peak")$])

  let pts = ()
  for i in range(0, 101) {
    let u = i * 0.1
    let r = u / (u + 1.0)
    pts.push((px(u), py(r)))
  }
  line(..pts, stroke: 1.25pt + accent)

  // 标注 B = B_1/2 (50%) 与 B = 9 B_1/2 (90%)
  circle((px(1.0), py(0.50)), radius: 0.09, fill: warn, stroke: none)
  line((px(1.0), oy), (px(1.0), py(0.50)), stroke: (paint: warn, thickness: 0.65pt, dash: "dashed"))
  content((px(1.25), py(0.43)), anchor: "west", tiny(text(fill: warn)[*半带宽拐点* $B = B_(1\/2) = T_0 dot "BW"_"peak"$]))

  circle((px(9.0), py(0.90)), radius: 0.09, fill: okcol, stroke: none)
  line((px(9.0), oy), (px(9.0), py(0.90)), stroke: (paint: okcol, thickness: 0.65pt, dash: "dashed"))
  content((px(8.75), py(0.77)), anchor: "east", tiny(text(fill: okcol)[$B = 9 B_(1\/2)$ 方达九成峰值]))

  // 右半部 (x in [7.60, 13.90]): 粒度与协议开销导致的总线流量放大
  let rx1 = 7.60
  let rx2 = 13.90

  unit(draw, (rx1, 4.30), (rx2, 5.58),
    align(center)[*单次传输总耗时与有效载荷带宽* \ #v(2pt)
      #tiny[$T(B) = T_0 + B_"wire" / ("BW"_"peak"), quad "BW"_"eff" = B_"useful" / T(B)$]],
    new: true, w: 0.8pt)

  // 缓存行粒度放大示意框
  rect((rx1, 2.38), (rx2, 4.04), radius: 0.10, fill: white, stroke: 0.8pt + ink)
  content(((rx1 + rx2) / 2, 3.78), anchor: "center", tiny[*稀疏访存下的 64 字节缓存行粒度放大*])
  let cw = (rx2 - rx1 - 0.50) / 8.0
  for j in range(8) {
    let cx = rx1 + 0.25 + j * cw
    let hit = (j == 2)
    rect((cx, 2.95), (cx + cw - 0.04, 3.50), radius: 0.04,
      fill: if hit { okcol.lighten(65%) } else { warn.lighten(86%) },
      stroke: 0.6pt + (if hit { okcol } else { warn.lighten(20%) }))
    content((cx + (cw - 0.04) / 2, 3.22), anchor: "center", tiny(if hit { [*8B*] } else { [废] }))
  }
  content(((rx1 + rx2) / 2, 2.64), anchor: "center", tiny[仅用 1 个 `double` 却搬运整行 64B，有效带宽跌至 $12.5\%$])

  // 协议帧包头与校验开销示意框
  rect((rx1, 0.45), (rx2, 2.12), radius: 0.10, fill: white, stroke: 0.8pt + ink)
  content(((rx1 + rx2) / 2, 1.86), anchor: "center", tiny[*总线与网络协议帧封装及 ECC 校验开销*])
  rect((rx1 + 0.25, 1.03), (rx1 + 1.65, 1.56), radius: 0.04, fill: gold.lighten(75%), stroke: 0.65pt + gold)
  content((rx1 + 0.95, 1.29), anchor: "center", tiny[包头寻址])
  rect((rx1 + 1.71, 1.03), (rx1 + 4.60, 1.56), radius: 0.04, fill: accent.lighten(75%), stroke: 0.65pt + accent)
  content((rx1 + 3.15, 1.29), anchor: "center", tiny[*应用有效载荷 $B_"useful"$*])
  rect((rx1 + 4.66, 1.03), (rx2 - 0.25, 1.56), radius: 0.04, fill: gold.lighten(75%), stroke: 0.65pt + gold)
  content(((rx1 + 4.66 + rx2 - 0.25) / 2, 1.29), anchor: "center", tiny[CRC/ECC])
  content(((rx1 + rx2) / 2, 0.72), anchor: "center", tiny[小包传输被固定包头稀释，合并大批次方可摊薄])
})
