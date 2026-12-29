#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.0), (8.3, 6.8), radius: 0.16, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((4.15, 6.35), small[中心化分发：源站出口受限])

  box-node(draw, (1.85, 4.70), (6.45, 5.80),
    small[中心源站（带宽 $C_s$）],
    fill-c: bad.lighten(90%), stroke-c: bad)

  for (cx, lbl) in ((1.45, "下载端 1"), (4.15, "下载端 2"), (6.85, "下载端 N")) {
    box-node(draw, (cx - 1.15, 2.30), (cx + 1.15, 3.30), tiny[#lbl], fill-c: white)
    line((4.15, 4.70), (cx, 3.30), stroke: 0.9pt + bad, mark: arrow(bad))
  }

  box-node(draw, (0.45, 0.40), (7.85, 1.75),
    [#tiny[终端只下不传，单机速率跌至 $C_s / N$]\ #tiny[百万节点并发拉取时源站出口耗尽]],
    fill-c: bad.lighten(92%), stroke-c: bad)

  rect((8.9, 0.0), (17.4, 6.8), radius: 0.16, fill: soft, stroke: 0.7pt + ink.lighten(45%))
  content((13.15, 6.35), small[对等网络：自供血容量线性扩展])

  box-node(draw, (10.75, 4.70), (15.55, 5.80),
    small[初始做种站（出口 $C_s$）],
    fill-c: accent.lighten(90%), stroke-c: accent)

  let peers = ((10.45, "节点 A (+u)"), (13.15, "节点 B (+u)"), (15.85, "节点 C (+u)"))
  for (px, plbl) in peers {
    box-node(draw, (px - 1.20, 2.30), (px + 1.20, 3.30), tiny[#plbl],
      fill-c: okc.lighten(90%), stroke-c: okc)
    line((13.15, 4.70), (px, 3.30), stroke: 0.8pt + accent, mark: arrow(accent))
  }

  line((11.65, 2.90), (11.95, 2.90), stroke: 0.9pt + okc, mark: arrow(okc))
  line((11.95, 2.66), (11.65, 2.66), stroke: 0.9pt + okc, mark: arrow(okc))
  line((14.35, 2.90), (14.65, 2.90), stroke: 0.9pt + okc, mark: arrow(okc))
  line((14.65, 2.66), (14.35, 2.66), stroke: 0.9pt + okc, mark: arrow(okc))

  box-node(draw, (9.35, 0.40), (16.95, 1.75),
    [#tiny[下载者同步上传分块，总供给 $C_s + N u$]\ #tiny[节点规模越大，全网聚合吞吐越高]],
    fill-c: okc.lighten(90%), stroke-c: okc)
})
