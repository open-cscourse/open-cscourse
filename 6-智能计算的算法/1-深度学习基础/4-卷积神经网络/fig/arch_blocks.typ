// 从经典金字塔小核堆叠到 ResNet 残差瓶颈块与 ConvNeXt 倒置大核演进。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *
  let bw = 5.4
  let gap = 0.6

  // 1. VGG 金字塔小核堆叠
  let x0 = 0.0
  rect((x0, 0), (x0 + bw, 6.8), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content((x0 + bw / 2, 6.35), anchor: "center", small[VGG 金字塔小核堆叠])
  content((x0 + bw / 2, 5.75), anchor: "center", tiny[输入特征 $x$（$C$ 通道）])
  line((x0 + bw / 2, 5.48), (x0 + bw / 2, 5.05), stroke: 0.75pt + ink, mark: arrow(ink))
  unit(draw, (x0 + 0.45, 4.15), (x0 + bw - 0.45, 5.02),
    tiny[$3 times 3$ 卷积 + ReLU（$C -> C$）], new: true)
  line((x0 + bw / 2, 4.15), (x0 + bw / 2, 3.72), stroke: 0.75pt + ink, mark: arrow(ink))
  unit(draw, (x0 + 0.45, 2.82), (x0 + bw - 0.45, 3.69),
    tiny[$3 times 3$ 卷积 + ReLU（$C -> C$）], new: true)
  line((x0 + bw / 2, 2.82), (x0 + bw / 2, 2.38), stroke: 0.75pt + ink, mark: arrow(ink))
  unit(draw, (x0 + 0.22, 1.55), (x0 + bw - 0.22, 2.35),
    tiny[$2 times 2$ 池化降采样，通道翻倍], bg: grey)
  unit(draw, (x0 + 0.22, 0.28), (x0 + bw - 0.22, 1.20),
    tiny[超二十层平直堆叠训练退化], bg: bad.lighten(93%), c: bad, w: 0.65pt)

  // 2. ResNet 残差恒等瓶颈块
  let x1 = bw + gap
  rect((x1, 0), (x1 + bw, 6.8), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content((x1 + bw / 2, 6.35), anchor: "center", small[ResNet 残差瓶颈块])
  content((x1 + bw / 2, 5.75), anchor: "center", tiny[输入特征 $x$（$4C$ 通道）])
  let rmid = x1 + 2.05
  line((x1 + bw / 2, 5.48), (rmid, 5.48), stroke: 0.75pt + ink)
  line((rmid, 5.48), (rmid, 5.08), stroke: 0.75pt + ink, mark: arrow(ink))
  unit(draw, (x1 + 0.35, 4.32), (x1 + 3.75, 5.05),
    tiny[$1 times 1$ 降维至 $C$], new: true, w: 0.7pt)
  line((rmid, 4.32), (rmid, 3.98), stroke: 0.75pt + ink, mark: arrow(ink))
  unit(draw, (x1 + 0.35, 3.22), (x1 + 3.75, 3.95),
    tiny[$3 times 3$ 空间卷积], new: true, w: 0.7pt)
  line((rmid, 3.22), (rmid, 2.88), stroke: 0.75pt + ink, mark: arrow(ink))
  unit(draw, (x1 + 0.35, 2.12), (x1 + 3.75, 2.85),
    tiny[$1 times 1$ 升回 $4C$], new: true, w: 0.7pt)
  line((rmid, 2.12), (rmid, 1.75), stroke: 0.75pt + ink, mark: arrow(ink))
  let sx1 = x1 + 4.90
  line((x1 + bw / 2, 5.48), (sx1, 5.48), stroke: 0.95pt + ok_col)
  line((sx1, 5.48), (sx1, 1.52), stroke: 0.95pt + ok_col)
  line((sx1, 1.52), (rmid + 0.25, 1.52), stroke: 0.95pt + ok_col, mark: arrow(ok_col))
  content((x1 + 4.35, 3.58), anchor: "center", tiny(text(fill: ok_col)[恒等\ 捷径]))
  circle((rmid, 1.52), radius: 0.21, fill: ok_col.lighten(85%), stroke: 0.8pt + ok_col)
  content((rmid, 1.52), anchor: "center", tiny[$+$])
  unit(draw, (x1 + 0.22, 0.28), (x1 + bw - 0.22, 1.15),
    tiny[$F(x)+x$，单位项 $I$ 直传梯度], bg: ok_col.lighten(92%), c: ok_col, w: 0.65pt)

  // 3. ConvNeXt 倒置大核块
  let x2 = 2 * (bw + gap)
  rect((x2, 0), (x2 + bw, 6.8), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content((x2 + bw / 2, 6.35), anchor: "center", small[ConvNeXt 现代倒置块])
  content((x2 + bw / 2, 5.75), anchor: "center", tiny[输入特征 $x$（$C$ 通道）])
  let cmid = x2 + 2.05
  line((x2 + bw / 2, 5.48), (cmid, 5.48), stroke: 0.75pt + ink)
  line((cmid, 5.48), (cmid, 5.08), stroke: 0.75pt + ink, mark: arrow(ink))
  unit(draw, (x2 + 0.35, 4.32), (x2 + 3.75, 5.05),
    tiny[$7 times 7$ 逐通道卷积], new: true, w: 0.7pt)
  line((cmid, 4.32), (cmid, 3.98), stroke: 0.75pt + ink, mark: arrow(ink))
  unit(draw, (x2 + 0.35, 3.22), (x2 + 3.75, 3.95),
    tiny[LN + $1 times 1$ 升至 $4C$], new: true, w: 0.7pt)
  line((cmid, 3.22), (cmid, 2.88), stroke: 0.75pt + ink, mark: arrow(ink))
  unit(draw, (x2 + 0.35, 2.12), (x2 + 3.75, 2.85),
    tiny[GELU + $1 times 1$ 回 $C$], new: true, w: 0.7pt)
  line((cmid, 2.12), (cmid, 1.75), stroke: 0.75pt + ink, mark: arrow(ink))
  let sx2 = x2 + 4.90
  line((x2 + bw / 2, 5.48), (sx2, 5.48), stroke: 0.95pt + ok_col)
  line((sx2, 5.48), (sx2, 1.52), stroke: 0.95pt + ok_col)
  line((sx2, 1.52), (cmid + 0.25, 1.52), stroke: 0.95pt + ok_col, mark: arrow(ok_col))
  content((x2 + 4.35, 3.58), anchor: "center", tiny(text(fill: ok_col)[恒等\ 捷径]))
  circle((cmid, 1.52), radius: 0.21, fill: ok_col.lighten(85%), stroke: 0.8pt + ok_col)
  content((cmid, 1.52), anchor: "center", tiny[$+$])
  unit(draw, (x2 + 0.35, 0.28), (x2 + bw - 0.35, 1.15),
    tiny[大核扩感受野，倒置瓶颈提吞吐], new: true, w: 0.65pt)
})
