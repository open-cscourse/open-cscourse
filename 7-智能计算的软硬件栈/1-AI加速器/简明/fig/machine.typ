// 一台深度学习处理器：一个核里有三块便笺、一块矩阵阵列和一个向量单元，
// 四个核共用一条片外通路。蓝色的部分是通用处理器上没有、专用化之后加进来的。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let both(c) = (start: ">", end: ">", fill: c, scale: 0.6)
  // 一个核
  rect((0, 1.0), (8.6, 4.5), radius: 0.12, stroke: 1pt + accent, fill: accent.lighten(96%))
  content((0.15, 4.62), anchor: "south-west", text(size: 6.5pt, fill: accent, weight: "bold")[一个核])
  unit(draw, (0.3, 3.5), (3.1, 4.15), small[输入便笺], new: true, bg: white)
  unit(draw, (0.3, 2.7), (3.1, 3.35), small[权重便笺], new: true, bg: white)
  unit(draw, (0.3, 1.9), (3.1, 2.55), small[输出便笺（32 位部分和）], new: true, bg: white)
  unit(draw, (0.3, 1.15), (3.1, 1.75), small[标量单元与地址生成器], new: true, bg: white)
  unit(draw, (4.3, 2.9), (8.3, 4.15), align(center)[矩阵运算单元 16×16\ #small[每拍 256 次乘加]],
    new: true, bg: white)
  unit(draw, (4.3, 1.9), (8.3, 2.7), align(center)[向量单元\ #small[激活、归一化、池化]],
    new: true, bg: white)
  for y in (3.825, 3.025) {
    line((3.1, y), (4.3, y), stroke: 0.9pt + accent, mark: both(accent))
  }
  line((3.1, 2.225), (3.7, 2.225), (3.7, 2.3), (4.3, 2.3), stroke: 0.9pt + accent, mark: both(accent))
  content((3.7, 4.22), anchor: "south", text(size: 6pt, fill: accent)[每拍 64 字节])
  // 另外三个核
  for (k, x) in ((2, 9.0), (3, 10.1), (4, 11.2)) {
    rect((x, 1.0), (x + 0.8, 4.5), radius: 0.12, stroke: 1pt + accent, fill: accent.lighten(92%))
    content((x + 0.4, 2.75), text(size: 6.5pt, fill: accent)[核 #k])
  }
  // 搬运引擎与片外存储
  unit(draw, (2.0, -0.4), (7.0, 0.25), small[搬运引擎，按块搬入搬出], new: true)
  unit(draw, (2.0, -1.7), (7.0, -1.05), small[片外主存])
  line((4.5, 0.25), (4.5, 1.0), stroke: 0.9pt + accent, mark: both(accent))
  line((4.5, -0.4), (4.5, -1.05), stroke: 0.9pt + ink, mark: both(ink))
  content((4.65, -0.72), anchor: "west", small[每周期 16 字节])
  for x in (9.4, 10.5, 11.6) {
    line((x, 1.0), (x, 0.55), (7.0, 0.55), (7.0, 0.25), stroke: 0.7pt + accent)
  }
  content((7.15, 0.0), anchor: "west", text(size: 6pt, fill: accent)[四个核共用这一道门])
  content((0, -2.15), anchor: "north-west", text(size: 6pt)[
    每块便笺都有两个缓冲区，一个在供阵列算，另一个在被搬运引擎填，于是搬运落进计算的时间里。])
})
