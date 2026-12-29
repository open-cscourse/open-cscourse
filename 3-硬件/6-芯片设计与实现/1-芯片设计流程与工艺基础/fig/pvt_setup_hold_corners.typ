// 工艺-电压-温度 PVT 最慢建立时间角与最快保持时间角包络
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：NMOS-PMOS 涨落五角包络空间
  rect((0, 0), (8.35, 6.60), radius: 0.14, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(35%))
  content((4.18, 6.18), anchor: "center", [工艺-电压-温度（PVT）五角包络])

  line((0.95, 1.05), (7.75, 1.05), stroke: 0.85pt + ink, mark: arrow(ink))
  line((0.95, 1.05), (0.95, 5.65), stroke: 0.85pt + ink, mark: arrow(ink))
  content((4.35, 0.55), anchor: "center", tiny[NMOS 导通速度（慢 $->$ 快）])
  content((1.12, 5.60), anchor: "west", tiny[PMOS 速度（慢 $->$ 快）])

  unit(draw, (1.30, 1.35), (3.55, 2.55),
    tiny[SS 慢角\ 0.72 V 低压], bg: bad.lighten(89%), c: bad)
  unit(draw, (1.30, 4.10), (3.55, 5.20),
    tiny[SF 偏斜角\ N 慢 P 快], bg: white, c: ink.lighten(25%))
  unit(draw, (3.25, 2.75), (5.50, 3.85),
    tiny[TT 典型角\ 0.80 V, 25 °C], bg: accent.lighten(90%), c: accent)
  unit(draw, (5.25, 1.35), (7.55, 2.45),
    tiny[FS 偏斜角\ N 快 P 慢], bg: white, c: ink.lighten(25%))
  unit(draw, (5.25, 4.05), (7.55, 5.25),
    tiny[FF 快角\ 0.88 V 高压], bg: okcol.lighten(89%), c: okcol)

  // 右栏：最慢建立角与最快保持角双端极值签核
  rect((8.90, 0), (17.40, 6.60), radius: 0.14, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(35%))
  content((13.15, 6.18), anchor: "center", [建立时间与保持时间双端签核准则])

  unit(draw, (9.25, 3.45), (17.05, 5.65),
    small[最慢建立时间角（防数据迟到）\
    核验 SS, 0.72 V, 125 °C 及低温反转角 -40 °C\
    800 ps 周期下 -40 °C 违例 -64.6 ps，降频可救],
    bg: bad.lighten(93%), c: bad)

  unit(draw, (9.25, 0.60), (17.05, 2.95),
    small[最快保持时间角（防同拍短路径穿透）\
    核验 FF, 0.88 V 高压角，不等式不含周期 $T_"clk"$\
    违例 -9.0 ps 流片后降频无效，须插延迟缓冲清零],
    bg: okcol.lighten(92%), c: okcol)
})
