// 读段堆叠变异检测：Phred 质量加权贝叶斯二倍体推断与局部组装/卷积拓展
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 8.0), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 7.62), anchor: "center", [读段堆叠的贝叶斯二倍体基因型推断与演进])

  rect((0.4, 2.55), (8.5, 7.15), radius: 0.12, fill: white, stroke: 0.75pt + blue)
  content((4.45, 6.75), anchor: "center", small(text(fill: blue)[场景一：测序噪声（10x 堆叠）]))

  boxnode(draw, (0.6, 5.45), (8.3, 6.3),
    tiny[参考 A：8 条 Q30（A）+ 2 条 Q10（C）],
    bg: slate_bg, c: slate)

  boxnode(draw, (0.6, 4.1), (8.3, 5.15),
    tiny[Q10 误码 10%，似然比偏向纯合 AA\ 叠高先验 $P("AA")=0.9985$ 滤除噪声],
    bg: blue_bg, c: blue)

  boxnode(draw, (0.6, 2.8), (8.3, 3.8),
    small(text(fill: blue)[判定：纯合 AA（$P("AA"|D) approx 0.9992$）]),
    bg: white, c: blue)

  rect((9.1, 2.55), (17.2, 7.15), radius: 0.12, fill: white, stroke: 0.75pt + green)
  content((13.15, 6.75), anchor: "center", small(text(fill: green)[场景二：真实杂合 SNV（20x 堆叠）]))

  boxnode(draw, (9.3, 5.45), (17.0, 6.3),
    tiny[参考 A：10 条 Q30（A）+ 10 条 Q30（C）],
    bg: slate_bg, c: slate)

  boxnode(draw, (9.3, 4.1), (17.0, 5.15),
    tiny[纯合 AA 需 10 次 Q30 同错，似然 $10^(-35)$\ 杂合 AC 似然维持 $(0.5)^20 approx 9.5 times 10^(-7)$],
    bg: green_bg, c: green)

  boxnode(draw, (9.3, 2.8), (17.0, 3.8),
    small(text(fill: green)[判定：杂合 AC（$"QUAL" = 257.5$）]),
    bg: white, c: green)

  line((4.45, 2.55), (4.45, 2.0), stroke: 0.85pt + slate, mark: arrow(slate))
  line((13.15, 2.55), (13.15, 2.0), stroke: 0.85pt + slate, mark: arrow(slate))

  boxnode(draw, (0.4, 0.35), (8.5, 2.0),
    tiny(text(fill: orange)[局部德布鲁因图重组装（HaplotypeCaller）\ 重建局部单倍型，消解插入缺失错配]),
    bg: orange_bg, c: orange)

  boxnode(draw, (9.1, 0.35), (17.2, 2.0),
    tiny(text(fill: purple)[多通道堆叠张量卷积（DeepVariant）\ 编码碱基、质量与链向，适配 GPU 推理]),
    bg: purple_bg, c: purple)
})
