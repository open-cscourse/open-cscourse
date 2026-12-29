// 逐层全图执行的浅层内存尖峰与按空间小块局部推理削峰
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左：逐层全图执行
  rect((0.0, 0.2), (8.0, 6.0), radius: 0.16, fill: grey_f, stroke: 0.85pt + grey_s)
  content((4.0, 5.55), [逐层全图执行（浅层激活尖峰）])

  line((0.6, 2.1), (7.4, 2.1), stroke: 0.75pt + grey_s)
  line((0.6, 3.55), (7.4, 3.55), stroke: (paint: orange_s, thickness: 0.95pt, dash: "dashed"))
  content((5.5, 3.88), small[#text(fill: orange_s)[片上 SRAM 上限]])

  rect((0.85, 2.1), (1.70, 4.75), fill: orange_f, stroke: 0.8pt + orange_s)
  rect((1.95, 2.1), (2.80, 5.05), fill: orange_f, stroke: 0.8pt + orange_s)
  rect((3.05, 2.1), (3.90, 3.30), fill: blue_f, stroke: 0.8pt + blue_s)
  rect((4.15, 2.1), (5.00, 2.85), fill: blue_f, stroke: 0.8pt + blue_s)
  rect((5.25, 2.1), (6.10, 2.60), fill: blue_f, stroke: 0.8pt + blue_s)
  rect((6.35, 2.1), (7.20, 2.48), fill: blue_f, stroke: 0.8pt + blue_s)

  content((1.28, 1.78), small[层 1])
  content((2.38, 1.78), small[层 2])
  content((3.48, 1.78), small[层 3])
  content((4.58, 1.78), small[层 4])
  content((5.68, 1.78), small[层 5])
  content((6.78, 1.78), small[深层])

  card(draw, (0.35, 0.42), (7.65, 1.45), small[浅层整图扩张激活超限，深层七成内存闲置], bg: orange_f, c: orange_s)

  // 右：分块局部推理
  rect((8.5, 0.2), (17.5, 6.0), radius: 0.16, fill: grey_f, stroke: 0.85pt + blue_s)
  content((13.0, 5.55), [按空间小块局部推理（MCUNetV2）])

  rect((8.95, 2.55), (10.95, 4.55), fill: white, stroke: 0.8pt + grey_s)
  rect((9.15, 3.20), (10.30, 4.35), fill: orange_f, stroke: 0.8pt + orange_s)
  rect((9.35, 3.40), (10.10, 4.15), fill: blue_f, stroke: 0.85pt + blue_s)
  content((9.95, 2.12), small[重叠输入块])
  content((9.95, 4.88), small[$(p+2M)^2$])

  card(draw, (11.75, 2.95), (14.35, 4.35), small[片上微型缓冲\ 串行跑完 $M$ 层], bg: blue_f, c: blue_s)

  rect((15.15, 2.65), (16.95, 4.45), fill: white, stroke: 0.8pt + grey_s)
  line((15.75, 2.65), (15.75, 4.45), stroke: 0.5pt + grey_s)
  line((16.35, 2.65), (16.35, 4.45), stroke: 0.5pt + grey_s)
  line((15.15, 3.25), (16.95, 3.25), stroke: 0.5pt + grey_s)
  line((15.15, 3.85), (16.95, 3.85), stroke: 0.5pt + grey_s)
  rect((15.15, 3.85), (15.75, 4.45), fill: green_f, stroke: 0.9pt + green_s)
  content((16.05, 2.12), small[拼满 $X^((M))$])
  content((16.05, 4.88), small[$p times p$ 小块])

  line((10.35, 3.75), (11.70, 3.75), stroke: 0.85pt + blue_s, mark: arrow(blue_s))
  line((14.40, 3.75), (15.10, 3.75), stroke: 0.85pt + green_s, mark: arrow(green_s))

  card(draw, (8.9, 0.45), (17.1, 1.42), small[免存全图中间扩张张量，峰值激活压低 4 至 8 倍], bg: green_f, c: green_s)
})
