#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 4.10), (17.60, 7.65), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + accent)
  content((8.80, 7.22), anchor: "center", text(fill: accent)[模式一 硬件透明缓存架构])

  box(draw, (0.45, 5.05), (4.05, 6.70), small[处理器核\ 片上缓存], bg: white, c: ink)
  line((4.05, 5.88), (5.55, 5.88), stroke: 0.85pt + ink, mark: arrow(ink))
  content((4.80, 6.28), anchor: "center", small[访存])

  box(draw, (5.55, 5.05), (10.55, 6.70), small[DRAM 硬件缓存\ 存标签与热数据], bg: accent.lighten(90%), c: accent)
  line((10.55, 5.88), (12.15, 5.88), stroke: 0.85pt + accent, mark: arrow(accent))
  content((11.35, 6.28), anchor: "center", small[缺失])

  box(draw, (12.15, 5.05), (17.15, 6.70), small[大容量 NVM 主存\ 全量可见地址], bg: okcol.lighten(90%), c: okcol)
  content((8.80, 4.50), anchor: "center", small[软件零改动并吸收写磨损，隐去 DRAM 容量且缺失串联查标签])

  rect((0, 0.10), (17.60, 3.75), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + okcol)
  content((8.80, 3.32), anchor: "center", text(fill: okcol)[模式二 统一编址冷热页迁移])

  box(draw, (0.45, 1.05), (4.45, 2.80), small[操作系统页表\ 热度采样监控], bg: white, c: ink)
  line((4.45, 2.35), (5.85, 2.50), stroke: 0.85pt + accent, mark: arrow(accent))
  line((4.45, 1.50), (5.85, 1.35), stroke: 0.85pt + okcol, mark: arrow(okcol))

  box(draw, (5.85, 2.05), (13.35, 2.95), small[快层 DRAM 驻留热页与写密集页], bg: accent.lighten(90%), c: accent)
  box(draw, (5.85, 0.90), (13.35, 1.80), small[慢层 NVM 驻留大容量温冷页], bg: okcol.lighten(90%), c: okcol)

  line((13.35, 2.50), (14.15, 2.50), stroke: 0.8pt + bad, mark: arrow(bad))
  line((14.15, 1.35), (13.35, 1.35), stroke: 0.8pt + bad, mark: arrow(bad))
  box(draw, (14.15, 1.05), (17.15, 2.80), small[热页提升\ 冷页降级], bg: bad.lighten(92%), c: bad)

  content((8.80, 0.48), anchor: "center", small[总容量全可见且无标签延迟，承担页迁移与快表刷新开销])
})
