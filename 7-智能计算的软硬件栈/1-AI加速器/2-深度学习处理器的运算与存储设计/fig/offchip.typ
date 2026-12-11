// 第 0 步：16×16 矩阵单元的三类操作数全部直接来自片外主存，蓝色是这一步新接上的通路。
// 每条矩阵指令的字节数与周期数由 ../code/d0.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = (end: ">", fill: accent, scale: 0.6)
  let two = (start: ">", end: ">", fill: accent, scale: 0.6)
  // 片外主存与片外端口
  unit(draw, (0, 1.0), (2.0, 4.5), [片外主存\ \ 输入特征图\ 权重\ 部分和])
  unit(draw, (2.8, 1.6), (4.4, 3.9), [片外端口\ \ 每周期\ 16 字节], new: true)
  line((2.0, 2.75), (2.8, 2.75), stroke: 1pt + accent, mark: two)
  // 16×16 的脉动阵列，这里画成 4×4 示意
  for r in range(4) {
    for c in range(4) {
      rect((6.4 + c * 0.66, 1.5 + r * 0.66), (6.4 + c * 0.66 + 0.56, 1.5 + r * 0.66 + 0.56),
        fill: accent.lighten(78%), stroke: 0.6pt + accent.darken(10%))
      content((6.68 + c * 0.66, 1.78 + r * 0.66), text(size: 5.5pt)[w])
    }
  }
  content((9.2, 2.7), anchor: "west", small[16×16 个\ 乘加单元])
  // 权重从上方装入
  line((3.6, 3.9), (3.6, 4.9), (7.06, 4.9), (7.06, 4.12), stroke: 1pt + accent, mark: ar)
  content((5.3, 5.0), anchor: "south", small(text(fill: accent)[权重 1024 字节]))
  // 输入从左侧逐拍推入
  for r in range(4) {
    line((4.4, 1.78 + r * 0.66), (6.4, 1.78 + r * 0.66), stroke: 0.8pt + accent,
      mark: (end: ">", fill: accent, scale: 0.5))
  }
  content((5.4, 4.0), anchor: "south", small(text(fill: accent)[输入 3136 字节]))
  // 部分和从下方进出
  line((3.6, 1.6), (3.6, 0.5), (7.72, 0.5), (7.72, 1.45), stroke: 1pt + accent, mark: two)
  content((5.9, 0.4), anchor: "north",
    small(text(fill: accent)[部分和读入 3136 字节，写回 3136 字节]))
  // 结论
  content((1.0, -0.4), anchor: "north-west", small[
    一条矩阵指令做 12544 次乘加，阵列只忙 49 拍，而它的 10432 个字节要占住端口 652 拍。])
})
