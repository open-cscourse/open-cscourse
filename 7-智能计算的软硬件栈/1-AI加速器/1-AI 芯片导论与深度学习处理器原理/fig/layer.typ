// 本小节反复用到的卷积层：32 个输入通道的 28×28 特征图，3×3 卷积核，32 个输出通道。
// 图中标出一次乘加从哪里取操作数，以及同一个数据被用到多少次。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let m = arrow(ink)
  // 画一摞通道：n 层，错开的矩形
  let stack(x, y, w, h, n, d, fill, stroke_) = {
    for i in range(n - 1, -1, step: -1) {
      rect((x + i * d, y + i * d), (x + i * d + w, y + i * d + h), fill: fill, stroke: 0.6pt + stroke_)
    }
  }
  // 输入特征图
  stack(0, 0, 2.6, 2.6, 5, 0.16, luma(248), ink)
  content((1.3, -0.3), small[输入特征图 28×28，32 个通道], anchor: "north")
  // 窗口
  rect((0.5, 1.1), (1.1, 1.7), fill: accent.lighten(70%), stroke: 1pt + accent)
  content((0.8, 1.4), text(size: 5.5pt, fill: accent.darken(20%))[3×3])
  // 卷积核
  stack(4.2, 1.1, 0.9, 0.9, 5, 0.1, accent.lighten(85%), accent)
  content((4.65, 0.8), small[一组权重 3×3，32 个输入通道], anchor: "north")
  content((4.65, 2.9), small[这样的权重一共 32 组], anchor: "south")
  // 输出
  stack(7.6, 0, 2.4, 2.4, 5, 0.16, luma(248), ink)
  content((8.8, -0.3), small[输出特征图 28×28，32 个通道], anchor: "north")
  rect((8.1, 1.0), (8.3, 1.2), fill: accent, stroke: 1pt + accent)
  // 连线
  line((1.15, 1.45), (4.15, 1.55), stroke: 0.9pt + accent, mark: arrow(accent))
  line((5.25, 1.55), (8.15, 1.25), stroke: 0.9pt + accent, mark: arrow(accent))
  content((6.7, 2.0), anchor: "south", align(center, text(size: 6.5pt, fill: accent)[
    一个输出元素要做\ 3×3×32 = 288 次乘加]))
  // 计数
  content((0, 4.6), anchor: "west", small[
    整个层一共 28×28×32×32×3×3 = 7 225 344 次乘加])
  content((0, 4.2), anchor: "west", small[
    三个张量合起来只有 63 104 个元素，每个权重被 784 个输出位置用到，每个输入元素被用到 288 次])
})
