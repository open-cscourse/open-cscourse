// 一条标量乘加指令与一条矩阵乘累加指令覆盖的运算量。蓝色是这一步新加的那条指令。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：一条标量乘加指令，32 条通道各做一次乘加
  content((1.6, 3.5), small[一条乘加指令：32 次乘加])
  for l in range(32) {
    let x = calc.rem(l, 8) * 0.38
    let y = 2.9 - calc.div-euclid(l, 8) * 0.38
    rect((x, y - 0.34), (x + 0.34, y), stroke: 0.4pt + ink, fill: grey)
  }
  content((1.52, 1.0), align(center, tiny[每条通道一个乘法器\ 和一个加法器]))

  // 右：一条矩阵乘累加指令，16×16×16
  let ox = 4.6
  content((ox + 3.6, 3.5), text(fill: accent, small[一条矩阵乘累加指令：4096 次乘加]))
  let blk(x0, y0, w, h, c, lab, sub) = {
    rect((x0, y0), (x0 + w, y0 + h), stroke: 0.9pt + c, fill: c.lighten(90%))
    for i in range(1, 4) {
      line((x0 + i * w / 4, y0), (x0 + i * w / 4, y0 + h), stroke: 0.25pt + c.lighten(55%))
      line((x0, y0 + i * h / 4), (x0 + w, y0 + i * h / 4), stroke: 0.25pt + c.lighten(55%))
    }
    content((x0 + w / 2, y0 + h + 0.2), tiny(lab))
    content((x0 + w / 2, y0 - 0.22), text(fill: c, tiny(sub)))
  }
  blk(ox, 1.1, 1.7, 1.7, ink, [A 16×16], [FP16])
  blk(ox + 2.1, 1.1, 1.7, 1.7, ink, [B 16×16], [FP16])
  blk(ox + 4.9, 1.1, 1.7, 1.7, accent, [D 16×16], [FP32])
  content((ox + 1.95, 1.95), [×])
  content((ox + 4.45, 1.95), [=])
  content((ox + 3.6, 0.45), align(center, tiny[K 维上的 16 项由硬件连加，部分和落在紧挨着\ 乘法器的高精度累加器上，不下到寄存器堆之外]))

  // 下：一条通路的流水，乘法在低精度上做、累加在高精度上做
  let py = -0.9
  unit(draw, (ox + 1.4, py - 0.34), (ox + 2.3, py + 0.34), tiny[乘法], new: true)
  unit(draw, (ox + 2.7, py - 0.34), (ox + 3.9, py + 0.34), tiny[加法树], new: true)
  unit(draw, (ox + 4.3, py - 0.34), (ox + 5.8, py + 0.34), tiny[FP32 累加器], new: true)
  line((ox + 2.3, py), (ox + 2.7, py), mark: arrow(ink), stroke: 0.7pt + ink)
  line((ox + 3.9, py), (ox + 4.3, py), mark: arrow(ink), stroke: 0.7pt + ink)
  line((ox + 5.8, py - 0.34), (ox + 5.8, py - 0.62), stroke: 0.7pt + accent)
  line((ox + 5.8, py - 0.62), (ox + 4.1, py - 0.62), stroke: 0.7pt + accent)
  line((ox + 4.1, py - 0.62), (ox + 4.1, py), mark: arrow(accent), stroke: 0.7pt + accent)
  content((ox + 1.25, py), anchor: "east", tiny[一路通路：])
})
