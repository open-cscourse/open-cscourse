// 数据中心 PUE/CUE/WUE 与隐含制造碳 vs 运行碳生命周期对比
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上半部分：数据中心能耗、水耗与碳流
  rect((0, 4.1), (17.6, 7.9), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 7.45), anchor: "center", text(fill: accent)[数据中心能效水效指标与全生命周期碳账构成])

  boxnode(draw, (0.4, 4.55), (4.3, 6.85),
    small(text(fill: orange)[半导体制造阶段\ 晶圆光刻 + HBM 封装\ 隐含碳 $C_"emb"$]),
    bg: orange_bg, c: orange)

  boxnode(draw, (5.1, 4.55), (9.5, 6.85),
    small(text(fill: blue)[机房配电与冷却\ $"PUE" = P_"total" / P_"IT"$\ 水效 $"WUE"$ 计淡水蒸发]),
    bg: blue_bg, c: blue)

  line((9.5, 5.7), (10.3, 5.7), stroke: 0.85pt + blue, mark: arrow(blue))

  boxnode(draw, (10.3, 4.55), (17.2, 6.85),
    small(text(fill: green)[运行碳排放与碳效指标\ $"CUE" = "PUE" times I_"grid"$\ $C_"op"(L) = L dot P_"IT" dot H dot "CUE"$]),
    bg: green_bg, c: green)

  // 下半部分：高绿电下 8 卡服务器 3 年 vs 5 年服役期碳摊销对比
  rect((0, 0), (17.6, 3.7), radius: 0.14, fill: white, stroke: 0.75pt + border)
  content((8.8, 3.25), anchor: "center", small(text(fill: ink)[高绿电液冷集群单台 8 卡服务器（$I_"grid"=0.08$, $"PUE"=1.12$, $P_"IT"=6$ kW）]))

  // 3 年服役条
  content((0.4, 2.3), anchor: "west", small[服役 3 年])
  boxnode(draw, (2.4, 1.85), (6.5, 2.75), tiny(text(fill: orange)[隐含碳 9.0 t (41.1%)]), bg: orange_bg, c: orange)
  boxnode(draw, (6.5, 1.85), (12.4, 2.75), tiny(text(fill: blue)[运行碳 12.9 t (58.9%)]), bg: blue_bg, c: blue)
  content((12.75, 2.3), anchor: "west", small(text(fill: redc)[年均 7.30 t/yr]))

  // 5 年服役条
  content((0.4, 0.95), anchor: "west", small[延寿 5 年])
  boxnode(draw, (2.4, 0.5), (6.5, 1.4), tiny(text(fill: orange)[隐含碳 9.0 t (29.5%)]), bg: orange_bg, c: orange)
  boxnode(draw, (6.5, 0.5), (14.2, 1.4), tiny(text(fill: green)[运行碳 21.5 t (70.5%)]), bg: green_bg, c: green)
  content((14.45, 0.95), anchor: "west", small(text(fill: green)[年均 6.10 t (-16.4%)]))
})
