// 同一组乘加单元的三种组织：向量单元、16×16 脉动阵列、达芬奇的 16³ Cube。
// 每个面板下面两行是它每拍的乘加次数，以及每读进一个操作数元素所做的乘加次数。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：一个向量乘加单元，16 个乘法器与一棵加法树
  content((2.1, 5.2), strong(small[16 通道向量乘加单元]))
  for k in range(4) {
    rect((0.5 + k * 0.72, 3.9), (1.02 + k * 0.72, 4.4), radius: 0.06, fill: grey, stroke: 0.7pt + ink)
    content((0.76 + k * 0.72, 4.15), text(size: 5pt)[×])
    line((0.76 + k * 0.72, 3.9), (2.1, 3.4), stroke: 0.5pt + ink)
  }
  content((3.35, 4.15), text(size: 5.5pt)[…])
  content((2.1, 4.75), text(size: 5.5pt)[16 个乘法器])
  unit(draw, (1.2, 2.9), (3.0, 3.4), text(size: 5.5pt)[加法树])
  line((2.1, 2.9), (2.1, 2.5), stroke: 0.8pt + ink, mark: arrow(ink))
  unit(draw, (1.2, 2.0), (3.0, 2.5), text(size: 5.5pt)[一个累加器])
  content((2.1, 1.25), text(size: 5.5pt)[每拍 16 次乘加])
  content((2.1, 0.85), text(size: 5.5pt, fill: accent)[每读一个元素做 0.5 次乘加])
  // 中：16×16 脉动阵列，归约沿列在时间上展开
  content((7.0, 5.2), strong(small[16×16 脉动阵列]))
  let g = 0.42
  for r in range(5) {
    for c in range(5) {
      rect((5.4 + c * g, 2.4 + (4 - r) * g), (5.4 + c * g + g - 0.06, 2.4 + (4 - r) * g + g - 0.06),
        fill: grey, stroke: 0.5pt + ink)
    }
  }
  content((7.75, 4.0), anchor: "west", text(size: 5pt)[…])
  line((4.9, 4.05), (5.35, 4.05), stroke: 0.8pt + ink, mark: arrow(ink))
  content((4.85, 4.35), anchor: "east", text(size: 5.5pt)[输入\ 逐拍进入])
  line((5.6, 2.35), (5.6, 1.95), stroke: 0.8pt + ink, mark: arrow(ink))
  content((6.9, 1.75), anchor: "north", text(size: 5.5pt)[部分和沿列向下走 16 拍])
  content((7.0, 1.25), text(size: 5.5pt)[每个单元一个乘法器，每拍 256 次乘加])
  content((7.0, 0.85), text(size: 5.5pt, fill: accent)[每读一个元素做 16 次乘加])
  // 右：16³ Cube，归约在空间上展开
  content((11.6, 5.2), strong(small[达芬奇的 16³ Cube]))
  for r in range(5) {
    for c in range(5) {
      let x = 10.0 + c * g
      let y = 2.4 + (4 - r) * g
      rect((x + 0.08, y - 0.08), (x + g - 0.06 + 0.08, y + g - 0.06 - 0.08),
        fill: accent.lighten(80%), stroke: 0.4pt + accent)
      rect((x, y), (x + g - 0.06, y + g - 0.06), fill: accent.lighten(88%), stroke: 0.5pt + accent)
    }
  }
  content((12.35, 4.0), anchor: "west", text(size: 5pt)[…])
  line((9.5, 4.05), (9.95, 4.05), stroke: 0.8pt + accent, mark: arrow(accent))
  content((9.45, 4.35), anchor: "east", text(size: 5.5pt)[一拍进来\ 两个分块])
  line((10.2, 2.35), (10.2, 1.95), stroke: 0.8pt + accent, mark: arrow(accent))
  content((11.5, 1.75), anchor: "north", text(size: 5.5pt)[一拍得到一整块部分和])
  content((11.6, 1.25), text(size: 5.5pt)[每个单元 16 个乘法器与一棵加法树，每拍 4096 次乘加])
  content((11.6, 0.85), text(size: 5.5pt, fill: accent)[每读一个元素做 16 次乘加])
})
