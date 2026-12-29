// 深度可分离卷积拆解逐通道空间滤波与 1x1 跨通道混合。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.4, 5.8), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content((8.7, 5.35), anchor: "center", small[深度可分离卷积解耦空间邻域滤波与跨通道线性投影])

  unit(draw, (0.40, 2.35), (3.00, 4.65),
    tiny[输入特征图 \ $C_"in" = 64$ \ $56 times 56$],
    bg: grey.lighten(25%), w: 0.75pt)

  line((3.00, 3.50), (3.70, 3.50), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (3.70, 2.25), (7.85, 4.75),
    tiny[第一步：逐通道空间卷积 \ 分组数 $G = C_"in" = 64$ \ 每通道独立滑过 $3 times 3$ 核 \ 开销 $H_"out" W_"out" C_"in" K^2$],
    new: true, w: 0.8pt)

  line((7.85, 3.50), (8.35, 3.50), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (8.35, 2.55), (10.40, 4.45),
    tiny[中间特征 \ $64$ 通道 \ $56 times 56$],
    bg: accent.lighten(94%), c: accent, w: 0.7pt)

  line((10.40, 3.50), (10.90, 3.50), stroke: 0.85pt + ok_col, mark: arrow(ok_col))

  unit(draw, (10.90, 2.25), (14.75, 4.75),
    tiny[第二步：$1 times 1$ 逐点卷积 \ 跨通道融合 $64 -> 128$ \ 开销 $H_"out" W_"out" C_"in" C_"out"$],
    bg: ok_col.lighten(91%), c: ok_col, w: 0.8pt)

  line((14.75, 3.50), (15.25, 3.50), stroke: 0.85pt + ok_col, mark: arrow(ok_col))

  unit(draw, (15.25, 2.35), (17.00, 4.65),
    tiny[输出特征 \ $C_"out" = 128$ \ $56 times 56$],
    bg: grey.lighten(25%), w: 0.75pt)

  unit(draw, (0.40, 0.35), (17.00, 1.75),
    tiny[相对标准 $3 times 3$ 卷积乘加比 $= 1 / C_"out" + 1 / K^2 = 1 / 128 + 1 / 9 approx 11.9%$（压缩 $8.41$ 倍，省去 $88.1%$ 乘加）],
    bg: ok_col.lighten(93%), c: ok_col, w: 0.75pt)
})
