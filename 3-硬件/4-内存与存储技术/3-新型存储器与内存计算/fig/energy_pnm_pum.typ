#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 4.55), (17.60, 7.40), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(25%))
  content((8.80, 6.98), anchor: "center", text(fill: accent)[片上运算与片外数据搬运能耗倒挂])

  content((3.70, 6.15), anchor: "east", small[64 位浮点乘加])
  rect((3.95, 5.92), (4.55, 6.38), radius: 0.06, fill: okcol.lighten(20%), stroke: 0.7pt + okcol)
  content((4.85, 6.15), anchor: "west", small[1 至 2 pJ（片上算术基准）])

  content((3.70, 5.20), anchor: "east", small[片外 64 位搬运])
  rect((3.95, 4.98), (11.65, 5.42), radius: 0.06, fill: bad.lighten(25%), stroke: 0.7pt + bad)
  content((11.95, 5.20), anchor: "west", small[6.4 至 12.8 nJ（高逾百倍）])

  rect((0, 0.10), (17.60, 4.20), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(25%))
  content((8.80, 3.75), anchor: "center", text(fill: accent)[存内计算 PUM 与近存计算 PNM 位置分野])

  box(draw, (0.40, 0.55), (5.35, 3.25),
    small[存储子阵列内\ 存内计算 PUM\ 电荷或电流物理效应\ 原位并行数万比特],
    bg: okcol.lighten(90%), c: okcol)

  line((5.35, 1.90), (6.45, 1.90), stroke: 1.1pt + okcol, mark: biarrow(okcol))
  content((5.90, 2.45), anchor: "center", small[阵列内])

  box(draw, (6.45, 0.55), (11.45, 3.25),
    small[存储体旁逻辑层\ 近存计算 PNM\ 紧邻存储体设数字核\ 聚合 4 至 16 倍带宽],
    bg: accent.lighten(90%), c: accent)

  line((11.45, 1.90), (13.45, 1.90), stroke: 1.1pt + bad, mark: biarrow(bad))
  content((12.45, 2.48), anchor: "center", small(text(fill: bad)[片外窄通道]))
  content((12.45, 1.32), anchor: "center", small(text(fill: bad)[百 pJ/bit]))

  box(draw, (13.45, 0.55), (17.20, 3.25),
    small[主机处理器\ CPU 与 GPU\ 重型张量算力\ 片上大缓存],
    bg: white, c: ink)
})
