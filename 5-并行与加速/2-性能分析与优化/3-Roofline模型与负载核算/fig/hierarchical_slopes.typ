#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  let ox = 1.60
  let oy = 1.00
  let pw = 8.75
  let ph = 5.65
  let lx(li) = ox + ((li + 0.6) / 4.9) * pw
  let ly(lp) = oy + ((lp - 2.3) / 4.0) * ph

  for (li, lbl) in ((0.0, [$1$]), (1.0, [$10$]), (2.0, [$10^2$]), (3.0, [$10^3$]), (4.0, [$10^4$])) {
    line((lx(li), oy), (lx(li), oy + ph), stroke: (paint: grey.darken(10%), thickness: 0.5pt))
    content((lx(li), oy - 0.30), anchor: "center", tiny[#lbl])
  }
  for (lp, lbl) in ((3.0, [$10^3$]), (4.0, [$10^4$]), (5.0, [$10^5$]), (6.0, [$10^6$])) {
    line((ox, ly(lp)), (ox + pw, ly(lp)), stroke: (paint: grey.darken(10%), thickness: 0.5pt))
    content((ox - 0.14, ly(lp)), anchor: "east", tiny[#lbl])
  }

  line((ox, oy), (ox + pw + 0.25, oy), stroke: 0.9pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ph + 0.25), stroke: 0.9pt + ink, mark: arrow(ink))
  content((ox + pw / 2, 0.20), anchor: "center", small[各级存储边界算术强度 $I_k$（FLOP/B）])
  content((ox - 0.10, oy + ph + 0.48), anchor: "west", small[吞吐率 $P$（GFLOP/s，H100 分层屋顶线）])

  // Flat compute roof 989 TFLOP/s (lp = 5.995)
  line((lx(1.477), ly(5.995)), (lx(4.3), ly(5.995)), stroke: 1.4pt + ink)
  content((lx(4.25), ly(6.22)), anchor: "east", tiny[张量峰值 989 TFLOP/s])

  // 1. On-chip SRAM 33 TB/s (lb = 4.519, ridge li = 1.477)
  line((lx(-0.6), ly(3.919)), (lx(1.477), ly(5.995)), stroke: 1.25pt + okcol)
  content((lx(1.05), ly(5.90)), anchor: "east", tiny(text(fill: okcol)[片上 SRAM 33 TB/s]))

  // 2. L2 cache 12 TB/s (lb = 4.079, ridge li = 1.916) with clean leader line to upper-left sky
  line((lx(-0.6), ly(3.479)), (lx(1.916), ly(5.995)), stroke: 1.25pt + accent)
  line((lx(0.45), ly(4.53)), (lx(0.10), ly(5.08)), stroke: 0.65pt + accent)
  content((lx(-0.48), ly(5.28)), anchor: "west", tiny(text(fill: accent)[L2 缓存 12 TB/s]))

  // 3. HBM3 3.35 TB/s (lb = 3.525, ridge li = 2.470), label cleanly in open corridor below orange line
  line((lx(-0.6), ly(2.925)), (lx(2.470), ly(5.995)), stroke: 1.35pt + gold)
  content((lx(0.30), ly(3.52)), anchor: "west", tiny(text(fill: gold)[HBM3 3.35 TB/s]))

  // 4. PCIe 5.0 x16 64 GB/s (lb = 1.806, ridge li = 4.189), label cleanly to the right of red dashed line
  line((lx(0.494), ly(2.3)), (lx(4.189), ly(5.995)), stroke: (paint: bad, thickness: 1.15pt, dash: "dashed"))
  content((lx(2.30), ly(3.50)), anchor: "west", tiny(text(fill: bad)[PCIe 64 GB/s]))

  // Tiling trajectory on HBM3 curve
  circle((lx(0.0), ly(3.525)), radius: 0.09, fill: bad, stroke: none)
  circle((lx(1.806), ly(5.331)), radius: 0.09, fill: accent, stroke: none)
  circle((lx(2.75), ly(5.93)), radius: 0.10, fill: okcol, stroke: none)
  line((lx(0.10), ly(3.62)), (lx(1.70), ly(5.22)), stroke: 0.9pt + purple, mark: arrow(purple))
  line((lx(1.90), ly(5.40)), (lx(2.65), ly(5.88)), stroke: 0.9pt + purple, mark: arrow(purple))

  let cx1 = 10.95
  let cx2 = 16.75
  box_card(draw, (cx1, 3.95), (cx2, 6.65),
    [#text(fill: gold)[输出驻留分块容量下界] \ #v(3pt)
     #tiny[最小块宽 $b_"min" = ceil(s dot I^*)$ \ 驻留三块需容量 $M_"min" = 3 s b_"min"^2$ \ 直跨 HBM 需 $2.10$ MB 超单核 SRAM]],
    bg: gold.lighten(93%), c: gold, w: 0.85pt)

  box_card(draw, (cx1, 1.00), (cx2, 3.60),
    [#text(fill: accent)[两级嵌套跨越机制] \ #v(3pt)
     #tiny[片上子块 $b=165$ 先跨 L2 拐点（$82$）\ 再借 $50$ MB 共享 L2 跨核复用输入 \ 等效宏块越过 HBM 拐点（$295$）]],
    bg: accent.lighten(93%), c: accent, w: 0.85pt)
})
