// 差分功耗分析（DPA）与硅片物理安全原语（SRAM PUF 与硬件 TRNG）
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 4.7), (17.8, 7.9), radius: 0.14, fill: slate_bg, stroke: 0.75pt + redc)
  content((8.9, 7.45), anchor: "center", text(fill: redc)[差分功耗分析（DPA）：统计剥离瞬态电流密钥])

  boxnode(draw, (0.4, 5.05), (5.5, 6.95),
    small(text(fill: slate)[采集数千条电流波形\ 对应不同明文加密过程]),
    bg: white, c: slate)
  line((5.5, 6.0), (6.25, 6.0), stroke: 0.85pt + slate, mark: arrow(slate))

  boxnode(draw, (6.25, 5.05), (11.55, 6.95),
    small(text(fill: orange)[按猜测子密钥分组\ 计算两组曲线均值差]),
    bg: orange_bg, c: orange)
  line((11.55, 6.0), (12.3, 6.0), stroke: 0.85pt + redc, mark: arrow(redc))

  boxnode(draw, (12.3, 5.05), (17.4, 6.95),
    small(text(fill: redc)[错猜抵消趋近于零\ 真子密钥现统计尖峰]),
    bg: red_bg, c: redc)

  rect((0, 0.0), (10.6, 4.25), radius: 0.14, fill: slate_bg, stroke: 0.75pt + blue)
  content((5.3, 3.8), anchor: "center", text(fill: blue)[SRAM PUF 模糊提取（断电零存盘）])

  boxnode(draw, (0.35, 1.95), (4.7, 3.35),
    small(text(fill: blue)[6T-SRAM 上电指纹\ $R' = R xor E$]),
    bg: blue_bg, c: blue)
  boxnode(draw, (0.35, 0.35), (4.7, 1.65),
    small[公开辅助数据\ $W = C xor R$],
    bg: white, c: slate)

  line((4.7, 2.65), (5.5, 2.05), stroke: 0.85pt + blue, mark: arrow(blue))
  line((4.7, 1.0), (5.5, 1.65), stroke: 0.85pt + slate, mark: arrow(slate))

  boxnode(draw, (5.5, 0.65), (10.25, 3.05),
    small(text(fill: green)[$R' xor W = C xor E$\ ECC 纠错剥离 $E$\ 哈希导出确定性根钥]),
    bg: green_bg, c: green)

  rect((11.0, 0.0), (17.8, 4.25), radius: 0.14, fill: slate_bg, stroke: 0.75pt + green)
  content((14.4, 3.8), anchor: "center", text(fill: green)[硬件 TRNG 熵源])

  boxnode(draw, (11.35, 2.4), (17.45, 3.4),
    small[热噪声与环形振荡器抖动],
    bg: white, c: slate)
  line((14.4, 2.4), (14.4, 1.95), stroke: 0.85pt + green, mark: arrow(green))

  boxnode(draw, (11.35, 0.35), (17.45, 1.95),
    small(text(fill: green)[健康自检 + 熵调理\ 持续播种 CSPRNG]),
    bg: green_bg, c: green)
})
