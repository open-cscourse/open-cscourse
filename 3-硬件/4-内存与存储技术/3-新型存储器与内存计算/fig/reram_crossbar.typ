#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0.20), (10.35, 7.25), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(25%))
  content((5.18, 6.78), anchor: "center", text(fill: accent)[阻变交叉阵列原位模拟乘累加])

  for i in range(3) {
    let y = 5.45 - i * 1.35
    box(draw, (0.35, y - 0.45), (2.75, y + 0.45), small[DAC $V_#(i+1)$], bg: accent.lighten(90%), c: accent)
    line((2.75, y), (9.80, y), stroke: 0.85pt + accent)
  }

  for j in range(3) {
    let x = 4.55 + j * 2.15
    line((x, 6.10), (x, 1.75), stroke: 0.85pt + ink, mark: arrow(ink))
    for i in range(3) {
      let y = 5.45 - i * 1.35
      circle((x, y), radius: 0.44, fill: okcol.lighten(88%), stroke: 0.75pt + okcol)
      content((x, y), anchor: "center", small[$G_(#(i+1),#(j+1))$])
    }
    box(draw, (x - 0.90, 0.50), (x + 0.90, 1.70), small[ADC\ 量化 $I_#(j+1)$], bg: bad.lighten(92%), c: bad)
  }

  box(draw, (10.85, 3.90), (17.55, 7.25),
    small[基尔霍夫定律单步矩阵向量乘\ 欧姆定律产电流 $V_i G_(i,j)$\ 同列位线电流自然汇流求和\ $I_j = sum_i V_i (G_(i,j)^+ - G_(i,j)^-)$],
    bg: okcol.lighten(90%), c: okcol)

  box(draw, (10.85, 0.20), (17.55, 3.50),
    small[混合信号开销与精度边界\ ADC 与 DAC 占面积功耗逾六成\ 压降与漂移限 4 至 8 位精度\ 多列分时复用适配低比特推理],
    bg: bad.lighten(92%), c: bad)
})
