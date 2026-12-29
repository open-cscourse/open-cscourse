// 特征金字塔多尺度融合在目标检测分层回归与语义分割跳跃解码中的复用。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  content((2.35, 6.15), anchor: "center", small[自底向上特征编码])
  content((9.15, 6.15), anchor: "center", small[自顶向下跨尺度融合])
  content((14.85, 6.15), anchor: "center", small[检测与分割复用])

  // 自底向上编码
  unit(draw, (0.30, 0.45), (4.40, 1.65),
    tiny[浅层 $C_2$：边缘精细], bg: grey.lighten(25%), w: 0.8pt)
  line((2.35, 1.65), (2.35, 2.35), stroke: 0.8pt + ink, mark: arrow(ink))
  content((2.15, 2.00), anchor: "east", tiny[$S=2$])

  unit(draw, (0.55, 2.35), (4.15, 3.55),
    tiny[中层 $C_3$：通道翻倍], bg: accent.lighten(93%), c: accent, w: 0.8pt)
  line((2.35, 3.55), (2.35, 4.25), stroke: 0.8pt + ink, mark: arrow(ink))
  content((2.15, 3.90), anchor: "east", tiny[$S=2$])

  unit(draw, (0.80, 4.25), (3.90, 5.45),
    tiny[深层 $C_4$：强语义], new: true, w: 0.85pt)

  // 横向跳跃
  line((3.90, 4.85), (7.55, 4.85), stroke: 0.85pt + ok_col, mark: arrow(ok_col))
  content((5.72, 5.18), anchor: "center", tiny(text(fill: ok_col)[$1 times 1$ 对齐]))

  line((4.15, 2.95), (6.55, 2.95), stroke: 0.85pt + ok_col, mark: arrow(ok_col))
  content((5.35, 3.28), anchor: "center", tiny(text(fill: ok_col)[横向跳跃]))

  line((4.40, 1.05), (6.55, 1.05), stroke: 0.85pt + ok_col, mark: arrow(ok_col))
  content((5.48, 1.38), anchor: "center", tiny(text(fill: ok_col)[横向跳跃]))

  // 自顶向下融合
  unit(draw, (7.55, 4.25), (10.75, 5.45),
    tiny[高层融合图 $P_4$ \ 检出大尺度目标], new: true, w: 0.85pt)

  line((9.15, 4.25), (9.15, 3.78), stroke: 0.8pt + accent)
  content((9.32, 4.00), anchor: "west", tiny[$2 times$ 上采样])
  circle((6.80, 2.95), radius: 0.22, fill: ok_col.lighten(85%), stroke: 0.8pt + ok_col)
  content((6.80, 2.95), anchor: "center", tiny[$+$])
  line((9.15, 3.78), (6.80, 3.78), stroke: 0.8pt + accent)
  line((6.80, 3.78), (6.80, 3.17), stroke: 0.8pt + accent, mark: arrow(accent))
  line((7.02, 2.95), (7.45, 2.95), stroke: 0.8pt + ok_col, mark: arrow(ok_col))

  unit(draw, (7.45, 2.35), (10.85, 3.55),
    tiny[中层融合图 $P_3$ \ 检出中尺度目标], new: true, w: 0.85pt)

  line((9.15, 2.35), (9.15, 1.88), stroke: 0.8pt + accent)
  content((9.32, 2.10), anchor: "west", tiny[$2 times$ 上采样])
  circle((6.80, 1.05), radius: 0.22, fill: ok_col.lighten(85%), stroke: 0.8pt + ok_col)
  content((6.80, 1.05), anchor: "center", tiny[$+$])
  line((9.15, 1.88), (6.80, 1.88), stroke: 0.8pt + accent)
  line((6.80, 1.88), (6.80, 1.27), stroke: 0.8pt + accent, mark: arrow(accent))
  line((7.02, 1.05), (7.35, 1.05), stroke: 0.8pt + ok_col, mark: arrow(ok_col))

  unit(draw, (7.35, 0.45), (10.95, 1.65),
    tiny[精细融合图 $P_2$ \ 兼具语义与锐利边界], new: true, w: 0.85pt)

  // 下游任务头
  line((10.75, 4.85), (12.35, 4.55), stroke: 0.75pt + accent, mark: arrow(accent))
  line((10.85, 2.95), (12.35, 4.05), stroke: 0.75pt + accent, mark: arrow(accent))
  unit(draw, (12.35, 3.45), (17.35, 5.35),
    tiny[FPN 多尺度目标检测 \ 按面积分流至对应层回归],
    bg: white, c: accent, w: 0.75pt)

  line((10.95, 1.05), (12.35, 1.35), stroke: 0.75pt + ok_col, mark: arrow(ok_col))
  unit(draw, (12.35, 0.45), (17.35, 2.35),
    tiny[U-Net 跳跃解码分割 \ 拼接浅层特征恢复轮廓],
    bg: white, c: ok_col, w: 0.75pt)
})
