// 6.1.5 大图邻居采样小批量训练与跨分区随机访存缓存缺失挑战
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *
  let W = 17.5

  // 左半幅 定长扇出子图采样 (0 .. 8.30)
  rect((0, 0.15), (8.30, 7.65), radius: 0.14, fill: white, stroke: 0.8pt + accent)
  content((4.15, 7.20), anchor: "center", small(text(fill: accent)[*定长扇出邻居采样（GraphSAGE）*]))

  let root = (4.15, 6.10)
  let h1s = ((2.05, 4.60), (4.15, 4.60), (6.25, 4.60))
  let h2s = ((1.00, 3.00), (2.30, 3.00), (3.40, 3.00), (5.30, 3.00), (6.50, 3.00), (7.40, 3.00))

  line(root, h1s.at(0), stroke: 1.05pt + accent, mark: arrow(accent))
  line(root, h1s.at(2), stroke: 1.05pt + accent, mark: arrow(accent))
  line(root, h1s.at(1), stroke: (paint: ink.lighten(55%), thickness: 0.7pt, dash: "dashed"))

  line(h1s.at(0), h2s.at(0), stroke: 0.95pt + okc, mark: arrow(okc))
  line(h1s.at(0), h2s.at(1), stroke: 0.95pt + okc, mark: arrow(okc))
  line(h1s.at(0), h2s.at(2), stroke: (paint: ink.lighten(55%), thickness: 0.7pt, dash: "dashed"))

  line(h1s.at(2), h2s.at(3), stroke: 0.95pt + okc, mark: arrow(okc))
  line(h1s.at(2), h2s.at(5), stroke: 0.95pt + okc, mark: arrow(okc))
  line(h1s.at(2), h2s.at(4), stroke: (paint: ink.lighten(55%), thickness: 0.7pt, dash: "dashed"))

  box-node(draw, (3.40, 5.75), (4.90, 6.48), tiny[*目标 $v_0$*], bg: bad.lighten(88%), c: bad, w: 0.9pt)

  for (idx, pt) in ((0, h1s.at(0)), (1, h1s.at(1)), (2, h1s.at(2))) {
    let keep = (idx != 1)
    box-node(draw, (pt.at(0) - 0.56, pt.at(1) - 0.32), (pt.at(0) + 0.56, pt.at(1) + 0.32),
      tiny(if keep { [采样] } else { [跳过] }),
      bg: if keep { accent.lighten(88%) } else { grey },
      c: if keep { accent } else { ink.lighten(45%) }, w: 0.75pt)
  }

  for (idx, pt) in ((0, h2s.at(0)), (1, h2s.at(1)), (2, h2s.at(2)), (3, h2s.at(3)), (4, h2s.at(4)), (5, h2s.at(5))) {
    let keep = (idx != 2 and idx != 4)
    circle(pt, radius: 0.24, fill: if keep { okc.lighten(86%) } else { grey }, stroke: 0.75pt + (if keep { okc } else { ink.lighten(45%) }))
  }

  content((1.25, 5.52), anchor: "center", tiny(text(fill: accent)[$s_1 = 2$]))
  content((0.95, 3.88), anchor: "center", tiny(text(fill: okc)[$s_2 = 2$]))

  box-node(draw, (0.35, 0.38), (7.95, 2.05),
    align(center)[#tiny[抑制 $K$ 跳邻域 $cal(O)(bar(d)^K)$ 指数膨胀\
      定长扇出采样支持大图小批量训练]],
    hi: true, w: 0.75pt)

  // 右半幅 跨分区随机跳转访存与缓存缺失 (8.75 .. 17.50)
  rect((8.75, 0.15), (W, 7.65), radius: 0.14, fill: white, stroke: 0.8pt + bad)
  content((13.12, 7.20), anchor: "center", small(text(fill: bad)[*跨分区跳转与随机访存缺失*]))

  box-node(draw, (9.10, 5.55), (17.15, 6.45),
    tiny[采样索引 `col_idx`: `[14, 8092, 53041]`],
    bg: grey.lighten(38%), w: 0.8pt)

  box-node(draw, (9.10, 3.00), (11.45, 4.55),
    align(center)[#tiny[*分区 0*]\ #tiny[行 `14`]\ #tiny[缓存命中]],
    bg: okc.lighten(90%), c: okc, w: 0.8pt)

  box-node(draw, (11.95, 3.00), (14.30, 4.55),
    align(center)[#tiny[*分区 3*]\ #tiny[行 `8092`]\ #tiny[*缓存缺失*]],
    bg: bad.lighten(92%), c: bad, w: 0.85pt)

  box-node(draw, (14.80, 3.00), (17.15, 4.55),
    align(center)[#tiny[*分区 9*]\ #tiny[行 `53041`]\ #tiny[*跨区通信*]],
    bg: bad.lighten(92%), c: bad, w: 0.85pt)

  line((10.65, 5.55), (10.28, 4.55), stroke: 0.85pt + okc, mark: arrow(okc))
  line((13.12, 5.55), (13.12, 4.55), stroke: 0.9pt + bad, mark: arrow(bad))
  line((15.60, 5.55), (15.98, 4.55), stroke: 0.9pt + bad, mark: arrow(bad))

  box-node(draw, (9.10, 0.38), (17.15, 2.05),
    align(center)[#tiny[非连续邻居跨远距内存随机跳转\
      空间局部性差，受限于随机访存带宽]],
    bg: bad.lighten(94%), c: bad, w: 0.75pt)
})
