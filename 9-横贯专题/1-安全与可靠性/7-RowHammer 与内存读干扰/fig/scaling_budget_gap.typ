// 多代 DRAM 临界翻转阈值微缩趋势与单刷新窗口激活余量对比
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (11.4, 7.6), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((5.7, 7.20), anchor: "center", text(fill: accent)[跨代最小阈值 $N_"RH"$ 与刷新窗口激活上限（对数轴）])

  line((1.4, 1.2), (10.9, 1.2), stroke: 0.85pt + ink)
  line((1.4, 1.2), (1.4, 6.75), stroke: 0.85pt + ink)

  for (val, yl) in (("$10^3$", 1.20), ("$10^4$", 2.80), ("$10^5$", 4.40), ("$10^6$", 6.00)) {
    line((1.3, yl), (10.8, yl), stroke: (paint: border, thickness: 0.5pt, dash: "dotted"))
    content((1.22, yl), anchor: "east", tiny(eval(val, mode: "markup")))
  }

  // y(v) = 1.2 + (log10(v) - 3.0) * 1.60
  line((1.4, 6.20), (10.8, 6.20), stroke: (paint: redc, thickness: 1.0pt, dash: "dashed"))
  content((6.1, 6.45), anchor: "center", tiny(text(fill: redc)[DDR4 64 ms 预算：1,328,973 次]))

  line((1.4, 5.69), (10.8, 5.69), stroke: (paint: orange, thickness: 0.9pt, dash: "dashed"))
  content((8.5, 5.44), anchor: "center", tiny(text(fill: orange)[DDR5 32 ms：643,116 次]))

  let bars = (
    (2.4, 4.63, "139K", "DDR3\n2013", blue, blue_bg),
    (4.6, 3.67, "35K", "DDR4\n2016", blue, blue_bg),
    (6.8, 2.80, "10K", "DDR4\n2020", orange, orange_bg),
    (9.0, 2.29, "4.8K", "LPDDR4/5\n先进节点", redc, red_bg),
  )
  for (cx, ty, top_lbl, x_lbl, sc, fc) in bars {
    rect((cx - 0.65, 1.2), (cx + 0.65, ty), fill: fc, stroke: 0.85pt + sc)
    content((cx, ty + 0.25), anchor: "center", tiny(text(fill: sc)[#top_lbl]))
    content((cx, 0.65), anchor: "center", tiny[#x_lbl])
  }

  line((10.15, 2.32), (10.15, 6.16), stroke: 1.0pt + redc, mark: (start: "stealth", end: "stealth", fill: redc, scale: 0.65))
  content((10.15, 4.24), anchor: "center",
    box(fill: white, inset: 2pt, tiny(text(fill: redc)[276x\ 余量])))

  rect((11.9, 0), (17.6, 7.6), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((14.75, 7.20), anchor: "center", text(fill: accent)[实测关键特性])

  boxnode(draw, (12.25, 5.40), (17.25, 6.65),
    small(text(fill: blue)[内部地址加扰\ 逻辑行不等同物理相邻]),
    bg: blue_bg, c: blue)

  boxnode(draw, (12.25, 3.78), (17.25, 5.03),
    small(text(fill: orange)[静态脆弱指纹\ 重启后高度可重复复现]),
    bg: orange_bg, c: orange)

  boxnode(draw, (12.25, 2.16), (17.25, 3.41),
    small(text(fill: redc)[行条纹压差效应\ 反电荷夹击翻转率最高]),
    bg: red_bg, c: redc)

  boxnode(draw, (12.25, 0.45), (17.25, 1.80),
    small(text(fill: green)[温度与刷新缩放\ 存在中温敏感窗口]),
    bg: green_bg, c: green)
})
