// 多输入多输出通道三维卷积核运算量账本与 1x1 逐点瓶颈降维。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左框：标准三维卷积核乘加账本
  rect((0, 0), (8.3, 6.0), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content((4.15, 5.55), anchor: "center", small[多通道标准卷积直接映射账本])

  unit(draw, (0.35, 3.05), (2.75, 4.75),
    tiny[输入张量 \ $C_"in" = 256$ \ $28 times 28$],
    bg: grey.lighten(25%), w: 0.7pt)

  line((2.75, 3.90), (3.30, 3.90), stroke: 0.8pt + bad, mark: arrow(bad))

  unit(draw, (3.30, 2.95), (5.60, 4.85),
    tiny[三维大核卷积 \ $128$ 组 \ $256 times 5 times 5$],
    bg: bad.lighten(92%), c: bad, w: 0.75pt)

  line((5.60, 3.90), (6.15, 3.90), stroke: 0.8pt + bad, mark: arrow(bad))

  unit(draw, (6.15, 3.05), (7.95, 4.75),
    tiny[输出张量 \ $C_"out" = 128$ \ $28 times 28$],
    bg: grey.lighten(25%), w: 0.7pt)

  unit(draw, (0.35, 0.40), (7.95, 2.35),
    tiny[参数量 $= C_"out" C_"in" K^2 = 8.19 times 10^5$ \ $"MACs" = H_"out" W_"out" C_"out" C_"in" K^2 = 6.42 times 10^8$],
    bg: bad.lighten(94%), c: bad, w: 0.7pt)

  // 右框：1x1 逐点卷积瓶颈先行降维
  rect((8.65, 0), (17.55, 6.0), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content((13.1, 5.55), anchor: "center", small[$1 times 1$ 逐点瓶颈先降维再空间滤波])

  unit(draw, (8.90, 3.05), (10.65, 4.75),
    tiny[输入 \ $256$ 通道],
    bg: grey.lighten(25%), w: 0.7pt)

  line((10.65, 3.90), (11.05, 3.90), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (11.05, 2.95), (13.00, 4.85),
    tiny[$1 times 1$ 瓶颈 \ 压至 $32$ 通道],
    new: true, w: 0.75pt)

  line((13.00, 3.90), (13.40, 3.90), stroke: 0.8pt + ok_col, mark: arrow(ok_col))

  unit(draw, (13.40, 2.95), (15.40, 4.85),
    tiny[$5 times 5$ 卷积 \ 扩至 $128$ 通道],
    bg: ok_col.lighten(91%), c: ok_col, w: 0.75pt)

  line((15.40, 3.90), (15.80, 3.90), stroke: 0.8pt + ok_col, mark: arrow(ok_col))

  unit(draw, (15.80, 3.05), (17.30, 4.75),
    tiny[输出 \ $128$ 通道],
    bg: grey.lighten(25%), w: 0.7pt)

  unit(draw, (8.90, 0.40), (17.30, 2.35),
    tiny[$"MACs" = 28^2 (256 times 32 + 32 times 128 times 25) = 8.67 times 10^7$ \ 保持 $5 times 5$ 空间感受野，省去 $86.5%$ 乘加运算],
    bg: ok_col.lighten(93%), c: ok_col, w: 0.75pt)
})
