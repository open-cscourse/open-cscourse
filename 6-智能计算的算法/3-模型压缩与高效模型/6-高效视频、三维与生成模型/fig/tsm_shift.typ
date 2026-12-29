#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.0, 1.4), (3.1, 3.0), [当前帧输入 $X_t$\ #small[$T times C times H times W$]], sc: grey-s, fc: grey-f)

  // 顶部恒等跳跃分支
  line((1.55, 3.0), (1.55, 4.4), (14.5, 4.4), (14.5, 3.0), stroke: 0.9pt + grey-s, mark: arrow(grey-s))
  content((8.0, 4.78), small[恒等跳跃分支保留当前帧完整空间特征])

  // 残差移位通道组
  card(draw, (3.9, 2.7), (8.9, 3.75), [前 $1\/8$ 通道移入 $t-1$ 帧], sc: blue-s, fc: blue-f)
  card(draw, (3.9, 1.5), (8.9, 2.55), [次 $1\/8$ 移入 $t+1$ 或置零], sc: orange-s, fc: orange-f)
  card(draw, (3.9, 0.3), (8.9, 1.35), [其余 $3\/4$ 保持当前 $t$ 帧], sc: grey-s, fc: grey-f)

  line((3.1, 2.2), (3.9, 3.22), stroke: 0.8pt + blue-s, mark: arrow(blue-s))
  line((3.1, 2.2), (3.9, 2.02), stroke: 0.8pt + orange-s, mark: arrow(orange-s))
  line((3.1, 2.2), (3.9, 0.82), stroke: 0.8pt + grey-s, mark: arrow(grey-s))

  card(draw, (9.6, 1.4), (12.6, 3.0), [标准二维卷积\ #small[零额外乘加融合]], sc: green-s, fc: green-f)
  line((8.9, 3.22), (9.6, 2.45), stroke: 0.8pt + green-s, mark: arrow(green-s))
  line((8.9, 2.02), (9.6, 2.20), stroke: 0.8pt + green-s, mark: arrow(green-s))
  line((8.9, 0.82), (9.6, 1.95), stroke: 0.8pt + green-s, mark: arrow(green-s))

  card(draw, (13.2, 1.4), (16.2, 3.0), [残差相加输出 $Y_t$\ #small[兼顾空间与运动]], sc: blue-s, fc: blue-f)
  line((12.6, 2.2), (13.2, 2.2), stroke: 0.9pt + blue-s, mark: arrow(blue-s))
})
