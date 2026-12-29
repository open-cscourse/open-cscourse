#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  let ox = 1.60
  let oy = 1.00
  let pw = 8.75
  let ph = 5.65
  let lx(li) = ox + ((li + 0.5) / 4.1) * pw
  let ly(lp) = oy + ((lp - 3.0) / 3.3) * ph

  for (li, lbl) in ((0.0, [$1$]), (1.0, [$10$]), (2.0, [$10^2$]), (3.0, [$10^3$])) {
    line((lx(li), oy), (lx(li), oy + ph), stroke: (paint: grey.darken(10%), thickness: 0.5pt))
    content((lx(li), oy - 0.30), anchor: "center", tiny[#lbl])
  }
  for (lp, lbl) in ((3.0, [$10^3$]), (4.0, [$10^4$]), (5.0, [$10^5$]), (6.0, [$10^6$])) {
    line((ox, ly(lp)), (ox + pw, ly(lp)), stroke: (paint: grey.darken(10%), thickness: 0.5pt))
    content((ox - 0.14, ly(lp)), anchor: "east", tiny[#lbl])
  }

  line((ox, oy), (ox + pw + 0.25, oy), stroke: 0.9pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ph + 0.25), stroke: 0.9pt + ink, mark: arrow(ink))
  content((ox + pw / 2, 0.20), anchor: "center", small[算术强度 $I$（FLOP/B，H100 精度跃迁与训推模态）])
  content((ox - 0.10, oy + ph + 0.48), anchor: "west", small[吞吐率 $P$（GFLOP/s）])

  // Common HBM3 bandwidth slope
  line((lx(-0.5), ly(3.025)), (lx(2.470), ly(5.995)), stroke: 1.4pt + gold)
  content((lx(0.95), ly(4.95)), anchor: "east", tiny(text(fill: gold)[HBM3 3.35 TB/s]))

  // FP32 vector ceiling 67 TFLOP/s
  line((lx(1.301), ly(4.826)), (lx(3.6), ly(4.826)), stroke: (paint: accent, thickness: 1.2pt, dash: "dashed"))
  content((lx(3.55), ly(4.54)), anchor: "east", tiny(text(fill: accent)[FP32 向量顶 67 TFLOP/s（$I^*=20$）]))

  // BF16 Tensor Core ceiling 989 TFLOP/s
  line((lx(2.470), ly(5.995)), (lx(3.6), ly(5.995)), stroke: 1.5pt + gold)
  content((lx(3.55), ly(6.22)), anchor: "east", tiny(text(fill: gold)[BF16 张量顶 989 TFLOP/s（$I^*=295$）]))

  // Dual jump from FP32 matrix (li = 2.45) to BF16 (li = 2.75)
  circle((lx(2.42), ly(4.826)), radius: 0.09, fill: accent, stroke: none)
  circle((lx(2.72), ly(5.995)), radius: 0.10, fill: okcol, stroke: none)
  line((lx(2.47), ly(4.826)), (lx(2.69), ly(4.826)), stroke: 0.9pt + purple, mark: arrow(purple))
  line((lx(2.72), ly(4.90)), (lx(2.72), ly(5.89)), stroke: 1.0pt + okcol, mark: arrow(okcol))
  content((lx(2.80), ly(5.45)), anchor: "west", tiny(text(fill: okcol)[训练与预填充]))

  // Decode modes trapped on slope
  circle((lx(0.0), ly(3.525)), radius: 0.10, fill: bad, stroke: 0.6pt + white)
  content((lx(0.14), ly(3.38)), anchor: "west", tiny(text(fill: bad)[解码 $B=1$]))

  circle((lx(0.813), ly(4.338)), radius: 0.10, fill: purple, stroke: 0.6pt + white)
  content((lx(0.95), ly(4.20)), anchor: "west", tiny(text(fill: purple)[长上下文批解码 $B=64$]))

  let cx1 = 10.95
  let cx2 = 16.75
  box_card(draw, (cx1, 3.95), (cx2, 6.65),
    [#text(fill: okcol)[混合精度双重跃迁] \ #v(3pt)
     #tiny[位宽减半令同维矩阵强度右移翻倍 \ 启用张量核心令峰值抬升近十五倍 \ 训练与预填充稳居半精度算力平顶]],
    bg: okcol.lighten(93%), c: okcol, w: 0.85pt)

  box_card(draw, (cx1, 1.00), (cx2, 3.60),
    [#text(fill: bad)[解码 KV 缓存带宽约束] \ #v(3pt)
     #tiny[每步读 $4 g L B S d$ 字节历史缓存 \ 缓存注意力强度恒为 $1 \/ g$ FLOP/B \ 批大小抵消，总强度被压在左斜坡]],
    bg: bad.lighten(93%), c: bad, w: 0.85pt)
})
