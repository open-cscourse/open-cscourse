#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 1.75), (5.50, 7.25), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + accent)
  content((2.75, 6.75), anchor: "center", text(fill: accent)[相变存储器 PCM])
  box(draw, (0.30, 4.45), (2.60, 6.15), small[有序晶态\ 低阻 1], bg: okcol.lighten(90%), c: okcol)
  box(draw, (2.90, 4.45), (5.20, 6.15), small[无序非晶\ 高阻 0], bg: white, c: ink)
  box(draw, (0.30, 2.05), (5.20, 4.05), small[硫系合金热脉冲相变\ 退火置 1，骤冷置 0], bg: white, c: accent)

  rect((6.05, 1.75), (11.55, 7.25), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + ink)
  content((8.80, 6.75), anchor: "center", text(fill: ink)[磁阻存储器 STT-MRAM])
  box(draw, (6.35, 4.45), (8.65, 6.15), small[平行磁化\ 低阻 1], bg: okcol.lighten(90%), c: okcol)
  box(draw, (8.95, 4.45), (11.25, 6.15), small[反平行态\ 高阻 0], bg: white, c: ink)
  box(draw, (6.35, 2.05), (11.25, 4.05), small[磁隧道结自旋极化翻转\ 纳秒读写，耐久 $10^(12)$ 次], bg: white, c: ink)

  rect((12.10, 1.75), (17.60, 7.25), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + accent)
  content((14.85, 6.75), anchor: "center", text(fill: accent)[阻变存储器 ReRAM])
  box(draw, (12.40, 4.45), (14.70, 6.15), small[细丝贯通\ 低阻 1], bg: okcol.lighten(90%), c: okcol)
  box(draw, (15.00, 4.45), (17.30, 6.15), small[细丝熔断\ 高阻 0], bg: white, c: ink)
  box(draw, (12.40, 2.05), (17.30, 4.05), small[氧化物导电细丝通断\ 契合 $4F^2$ 交叉阵列], bg: white, c: accent)

  box(draw, (0, 0.05), (17.60, 1.40),
    small[字节寻址且掉电保持（读 20 至 150 ns），高密相变与阻变写慢且耐久有限，需差分翻转写抑制磨损],
    bg: bad.lighten(92%), c: bad)
})
