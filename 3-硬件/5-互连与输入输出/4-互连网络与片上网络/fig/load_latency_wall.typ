// 3.5.4 64 核均匀流量下不同拓扑与多虚通道的负载延迟渐近墙
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (16.8, 6.3), radius: 0.14, fill: grey.lighten(65%), stroke: 0.7pt + ink.lighten(40%))
  content((8.4, 5.88), anchor: "center", small[64 核均匀随机流量下的排队延迟与对分饱和渐近墙])

  // 坐标区原点 (1.6, 1.15) -> (10.6, 5.25), x: 0..0.9 (10 units per 1.0), y: 0..100
  rect((1.55, 1.10), (10.75, 5.35), fill: white, stroke: 0.6pt + grey)
  line((1.55, 1.10), (10.85, 1.10), stroke: 0.9pt + ink, mark: arrow(ink))
  line((1.55, 1.10), (1.55, 5.45), stroke: 0.9pt + ink, mark: arrow(ink))

  content((6.15, 0.42), anchor: "center", tiny[单核注入率 $lambda$（微片/周期）])
  content((0.72, 3.30), anchor: "center", tiny[平均\ 延迟\ （拍）])

  for (xv, lb) in ((1.55, "0"), (2.80, "0.125"), (4.55, "0.30"), (6.55, "0.50"), (9.55, "0.80")) {
    line((xv, 1.10), (xv, 1.00), stroke: 0.7pt + ink)
    content((xv, 0.80), anchor: "center", tiny[#lb])
  }
  for (yv, lb) in ((1.90, "20"), (2.90, "50"), (4.50, "100")) {
    line((1.55, yv), (1.45, yv), stroke: 0.7pt + ink)
    content((1.18, yv), anchor: "center", tiny[#lb])
  }

  // 渐近墙虚线
  line((2.80, 1.10), (2.80, 5.25), stroke: (paint: bad, thickness: 0.75pt, dash: "dashed"))
  line((6.55, 1.10), (6.55, 5.25), stroke: (paint: accent, thickness: 0.75pt, dash: "dashed"))

  // 曲线 1：双向环网 (T0 ~ 50, wall at 0.125)
  line((1.55, 2.85), (1.95, 3.00), (2.30, 3.35), (2.55, 4.05), (2.70, 5.20), stroke: 1.25pt + bad)
  // 曲线 2：二维网格单 FIFO (HoL 早饱和 ~0.29)
  line((1.55, 2.02), (2.45, 2.12), (3.25, 2.38), (3.85, 2.95), (4.22, 3.90), (4.40, 5.20), stroke: 1.25pt + gold)
  // 曲线 3：二维网格多 VC (逼近 0.50 对分墙)
  line((1.55, 2.02), (2.80, 2.10), (4.15, 2.28), (5.25, 2.68), (5.95, 3.55), (6.30, 5.20), stroke: 1.25pt + accent)
  // 曲线 4：折叠环面多 VC (更低零负载延迟，更高饱和吞吐)
  line((1.55, 1.72), (3.55, 1.78), (5.55, 1.92), (7.35, 2.25), (8.65, 2.95), (9.35, 4.25), (9.65, 5.20), stroke: 1.25pt + okcol)

  // 右侧图例与定量说明框
  boxnode(draw, (11.15, 1.10), (16.45, 5.35),
    tiny[#text(fill: bad)[红线：双向环网（上限 0.125）]\
      #text(fill: gold)[橙线：网格单队列（队头阻塞）]\
      #text(fill: accent)[蓝线：网格多虚道（上限 0.50）]\
      #text(fill: okcol)[绿线：折叠环面多虚道]\ \
      轻载延迟由零负载跳数决定\ 重载逼近对分墙时排队剧增],
    bg: white, c: ink.lighten(25%))
})
