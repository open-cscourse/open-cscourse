// 存储耦合加速引擎在处理器簇里的位置：它与处理器核共享同一片 L1，但走一条不做仲裁的浅路由器分支。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左：加速引擎与处理器核共享同一片 L1
  rect((0.1, 0.4), (7.3, 5.2), radius: 0.14, stroke: 1pt + ink, fill: luma(252))
  content((0.3, 5.05), anchor: "north-west", small[处理器簇])
  for k in range(6) {
    rect((0.4 + k * 0.72, 3.9), (0.4 + k * 0.72 + 0.62, 4.5), radius: 0.08,
      fill: luma(235), stroke: 0.7pt + ink)
    content((0.71 + k * 0.72, 4.2), text(size: 5.5pt)[核])
  }
  unit(draw, (5.0, 3.5), (7.1, 4.5), small[加速引擎], new: true)
  unit(draw, (0.4, 2.9), (4.72, 3.4), text(size: 5.5pt)[对数互连（全交叉开关与轮转仲裁）])
  unit(draw, (5.0, 2.9), (7.1, 3.4), text(size: 5.5pt)[浅路由器], new: true)
  unit(draw, (0.4, 2.0), (7.1, 2.5), text(size: 5.5pt)[末级仲裁（带防饥饿限制的不对称优先级）])
  for k in range(8) {
    rect((0.4 + k * 0.85, 1.0), (0.4 + k * 0.85 + 0.72, 1.6), radius: 0.06,
      fill: luma(235), stroke: 0.7pt + ink)
    content((0.76 + k * 0.85, 1.3), text(size: 5pt)[存储体])
  }
  content((3.75, 0.85), anchor: "north", text(size: 5.5pt)[L1 紧耦合数据存储])
  for k in range(6) { line((0.71 + k * 0.72, 3.9), (0.71 + k * 0.72, 3.4), stroke: 0.6pt + ink) }
  line((6.05, 3.5), (6.05, 3.4), stroke: 0.8pt + accent)
  line((2.56, 2.9), (2.56, 2.5), stroke: 0.7pt + ink)
  line((6.05, 2.9), (6.05, 2.5), stroke: 0.8pt + accent)
  for k in range(8) { line((0.76 + k * 0.85, 2.0), (0.76 + k * 0.85, 1.6), stroke: 0.6pt + ink) }
})
