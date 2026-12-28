// 6.1.4 经典卷积神经网络核心模块演进对比图（VGG、Inception、ResNet、ConvNeXt）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.18
  let gap = 0.38
  // 总宽 4 * 3.18 + 3 * 0.38 = 13.86 cm

  // 1. VGG 均质小核堆叠块
  let x0 = 0.0
  rect((x0, 0.10), (x0 + bw, 5.85), radius: 0.12, fill: white, stroke: 0.8pt + ink)
  content((x0 + bw / 2, 5.52), anchor: "center", [*VGG 小核堆叠*])
  content((x0 + bw / 2, 5.06), anchor: "center", tiny[输入特征 $x$（$C$ 通道）])
  line((x0 + bw / 2, 4.86), (x0 + bw / 2, 4.52), stroke: 0.75pt + ink, mark: arrow(ink))
  unit(draw, (x0 + 0.22, 3.72), (x0 + bw - 0.22, 4.50),
    tiny[$3 times 3$ 卷积 + ReLU \ 通道保持 $C -> C$], new: true)
  line((x0 + bw / 2, 3.72), (x0 + bw / 2, 3.38), stroke: 0.75pt + ink, mark: arrow(ink))
  unit(draw, (x0 + 0.22, 2.58), (x0 + bw - 0.22, 3.36),
    tiny[$3 times 3$ 卷积 + ReLU \ 通道保持 $C -> C$], new: true)
  line((x0 + bw / 2, 2.58), (x0 + bw / 2, 2.24), stroke: 0.75pt + ink, mark: arrow(ink))
  unit(draw, (x0 + 0.22, 1.56), (x0 + bw - 0.22, 2.22),
    tiny[$2 times 2$ 最大池化降采样], bg: grey)
  unit(draw, (x0 + 0.16, 0.26), (x0 + bw - 0.16, 1.24),
    tiny[模块化重复堆叠小核 \ 空间减半时通道翻倍], bg: grey.lighten(35%), c: ink.lighten(35%), w: 0.6pt)

  // 2. Inception 降维多分支块
  let x1 = bw + gap
  rect((x1, 0.10), (x1 + bw, 5.85), radius: 0.12, fill: white, stroke: 0.8pt + ink)
  content((x1 + bw / 2, 5.52), anchor: "center", [*Inception 多分支*])
  content((x1 + bw / 2, 5.06), anchor: "center", tiny[输入特征 $x$（$C$ 通道）])
  let bx_a = x1 + 0.14
  let bx_b = x1 + 1.13
  let bx_c = x1 + 2.12
  let sw = 0.92
  for cx in (bx_a + sw / 2, bx_b + sw / 2, bx_c + sw / 2) {
    line((x1 + bw / 2, 4.86), (cx, 4.48), stroke: 0.65pt + ink, mark: arrow(ink))
  }
  unit(draw, (bx_a, 3.82), (bx_a + sw, 4.46), tiny[$1 times 1$\ 降维], bg: warn.lighten(90%), c: warn, w: 0.65pt)
  unit(draw, (bx_b, 3.82), (bx_b + sw, 4.46), tiny[$1 times 1$\ 降维], bg: warn.lighten(90%), c: warn, w: 0.65pt)
  unit(draw, (bx_c, 3.82), (bx_c + sw, 4.46), tiny[$3 times 3$\ 池化], bg: grey, w: 0.65pt)
  for cx in (bx_a + sw / 2, bx_b + sw / 2, bx_c + sw / 2) {
    line((cx, 3.82), (cx, 3.44), stroke: 0.65pt + ink, mark: arrow(ink))
  }
  unit(draw, (bx_a, 2.74), (bx_a + sw, 3.42), tiny[$3 times 3$\ 卷积], new: true, w: 0.65pt)
  unit(draw, (bx_b, 2.74), (bx_b + sw, 3.42), tiny[$5 times 5$\ 卷积], new: true, w: 0.65pt)
  unit(draw, (bx_c, 2.74), (bx_c + sw, 3.42), tiny[$1 times 1$\ 投影], bg: warn.lighten(90%), c: warn, w: 0.65pt)
  for cx in (bx_a + sw / 2, bx_b + sw / 2, bx_c + sw / 2) {
    line((cx, 2.74), (x1 + bw / 2, 2.24), stroke: 0.65pt + ink, mark: arrow(ink))
  }
  unit(draw, (x1 + 0.20, 1.56), (x1 + bw - 0.20, 2.22),
    tiny[沿通道维拼接各路特征], new: true)
  unit(draw, (x1 + 0.16, 0.26), (x1 + bw - 0.16, 1.24),
    tiny[$1 times 1$ 瓶颈先压缩通道 \ 并行捕获多尺度信息], bg: grey.lighten(35%), c: ink.lighten(35%), w: 0.6pt)

  // 3. ResNet 残差瓶颈块
  let x2 = 2 * (bw + gap)
  rect((x2, 0.10), (x2 + bw, 5.85), radius: 0.12, fill: white, stroke: 0.8pt + ink)
  content((x2 + bw / 2, 5.52), anchor: "center", [*ResNet 残差瓶颈*])
  content((x2 + bw / 2, 5.06), anchor: "center", tiny[输入特征 $x$（$4C$ 通道）])
  let rx_mid = x2 + 1.15
  line((x2 + bw / 2, 4.86), (rx_mid, 4.86), stroke: 0.7pt + ink)
  line((rx_mid, 4.86), (rx_mid, 4.54), stroke: 0.75pt + ink, mark: arrow(ink))
  unit(draw, (x2 + 0.14, 3.94), (x2 + 2.16, 4.52),
    tiny[$1 times 1$ 降维至 $C$], new: true, w: 0.7pt)
  line((rx_mid, 3.94), (rx_mid, 3.66), stroke: 0.75pt + ink, mark: arrow(ink))
  unit(draw, (x2 + 0.14, 3.06), (x2 + 2.16, 3.64),
    tiny[$3 times 3$ 空间卷积], new: true, w: 0.7pt)
  line((rx_mid, 3.06), (rx_mid, 2.78), stroke: 0.75pt + ink, mark: arrow(ink))
  unit(draw, (x2 + 0.14, 2.18), (x2 + 2.16, 2.76),
    tiny[$1 times 1$ 升维至 $4C$], new: true, w: 0.7pt)
  line((rx_mid, 2.18), (rx_mid, 1.78), stroke: 0.75pt + ink, mark: arrow(ink))
  let sx2 = x2 + 2.90
  line((x2 + bw / 2, 4.86), (sx2, 4.86), stroke: 0.95pt + ok_col)
  line((sx2, 4.86), (sx2, 1.62), stroke: 0.95pt + ok_col)
  line((sx2, 1.62), (rx_mid + 0.22, 1.62), stroke: 0.95pt + ok_col, mark: arrow(ok_col))
  content((x2 + 2.54, 3.35), anchor: "center", tiny(text(fill: ok_col)[*恒等*\ *捷径*]))
  circle((rx_mid, 1.62), radius: 0.18, fill: ok_col.lighten(85%), stroke: 0.8pt + ok_col)
  content((rx_mid, 1.62), anchor: "center", tiny[*$+$*])
  content((rx_mid + 0.96, 1.40), anchor: "center", tiny[$F(x) + x$])
  unit(draw, (x2 + 0.16, 0.26), (x2 + bw - 0.16, 1.24),
    tiny[恒等支路无损回传梯度 \ 彻底攻克百层退化难题], bg: ok_col.lighten(92%), c: ok_col, w: 0.65pt)

  // 4. ConvNeXt 倒置大核块
  let x3 = 3 * (bw + gap)
  rect((x3, 0.10), (x3 + bw, 5.85), radius: 0.12, fill: white, stroke: 0.8pt + ink)
  content((x3 + bw / 2, 5.52), anchor: "center", [*ConvNeXt 现代块*])
  content((x3 + bw / 2, 5.06), anchor: "center", tiny[输入特征 $x$（$C$ 通道）])
  let cx_mid = x3 + 1.15
  line((x3 + bw / 2, 4.86), (cx_mid, 4.86), stroke: 0.7pt + ink)
  line((cx_mid, 4.86), (cx_mid, 4.54), stroke: 0.75pt + ink, mark: arrow(ink))
  unit(draw, (x3 + 0.14, 3.94), (x3 + 2.16, 4.52),
    tiny[$7 times 7$ 深度卷积], new: true, w: 0.7pt)
  line((cx_mid, 3.94), (cx_mid, 3.66), stroke: 0.75pt + ink, mark: arrow(ink))
  unit(draw, (x3 + 0.14, 3.06), (x3 + 2.16, 3.64),
    tiny[LN + $1 times 1$ 升 $4C$], new: true, w: 0.7pt)
  line((cx_mid, 3.06), (cx_mid, 2.78), stroke: 0.75pt + ink, mark: arrow(ink))
  unit(draw, (x3 + 0.14, 2.18), (x3 + 2.16, 2.76),
    tiny[GELU + $1 times 1$ 回 $C$], new: true, w: 0.7pt)
  line((cx_mid, 2.18), (cx_mid, 1.78), stroke: 0.75pt + ink, mark: arrow(ink))
  let sx3 = x3 + 2.90
  line((x3 + bw / 2, 4.86), (sx3, 4.86), stroke: 0.95pt + ok_col)
  line((sx3, 4.86), (sx3, 1.62), stroke: 0.95pt + ok_col)
  line((sx3, 1.62), (cx_mid + 0.22, 1.62), stroke: 0.95pt + ok_col, mark: arrow(ok_col))
  content((x3 + 2.54, 3.35), anchor: "center", tiny(text(fill: ok_col)[*恒等*\ *捷径*]))
  circle((cx_mid, 1.62), radius: 0.18, fill: ok_col.lighten(85%), stroke: 0.8pt + ok_col)
  content((cx_mid, 1.62), anchor: "center", tiny[*$+$*])
  content((cx_mid + 0.96, 1.40), anchor: "center", tiny[$F(x) + x$])
  unit(draw, (x3 + 0.16, 0.26), (x3 + bw - 0.16, 1.24),
    tiny[大核深度卷积扩感受野 \ 倒置瓶颈融合现代设计], bg: accent.lighten(92%), c: accent, w: 0.65pt)
})
