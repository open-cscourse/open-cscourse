// 6.1.1 假设空间容量扩张下的欠拟合、偏差方差经典 U 型权衡与现代过参数化双下降。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 6.8), radius: 0.14, fill: white, stroke: 0.8pt + ink.lighten(30%))
  content((8.8, 6.38), anchor: "center",
    [*假设空间容量扩张：经典偏差方差 U 形权衡与现代过参数化双下降*])

  // 坐标轴
  let ox = 1.45
  let oy = 1.05
  line((ox, oy), (16.80, oy), stroke: 0.85pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, 5.75), stroke: 0.85pt + ink, mark: arrow(ink))
  content((9.10, 0.42), anchor: "center", tiny[假设空间容量 $p$（多项式阶数或模型自由参数规模）])
  content((0.55, 3.40), anchor: "center", angle: 90deg, tiny[均方预测风险])

  // 插值阈值竖虚线 x = 9.60 (p ≈ N)
  line((9.60, oy), (9.60, 5.65), stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"))
  content((9.60, 5.82), anchor: "south", tiny(text(fill: bad)[*插值阈值 $p approx N$*]))

  // 经典最优容量竖虚线 x = 5.20
  line((5.20, oy), (5.20, 2.35), stroke: (paint: okc, thickness: 0.75pt, dash: "dashed"))

  // 区域标注
  content((5.40, 5.35), anchor: "center", tiny[经典欠参数化区（$p < N$）])
  content((13.30, 5.35), anchor: "center", tiny(text(fill: accent)[现代过参数化区（$p >> N$）]))

  // 训练风险曲线：在 p = N 处降至零并保持平坦
  let tr_pts = (
    (1.90, 4.30), (3.40, 2.85), (5.20, 1.85), (7.30, 1.38),
    (9.60, 1.12), (12.00, 1.10), (14.50, 1.10), (16.30, 1.10)
  )
  catmull(..tr_pts, stroke: (paint: accent, thickness: 1.1pt, dash: "dashed"))
  content((6.85, 1.65), anchor: "center", tiny(text(fill: accent)[训练风险 $hat(R)_"train"$]))

  // 测试风险双下降曲线：先 U 形至 p ≈ N 尖峰，再随最小范数隐式正则平滑下降
  let te_left = (
    (1.90, 4.75), (3.30, 3.25), (5.20, 2.35), (7.30, 3.05), (9.10, 4.55), (9.60, 5.10)
  )
  let te_right = (
    (9.60, 5.10), (10.30, 4.05), (11.60, 2.75), (13.60, 2.05), (16.30, 1.78)
  )
  catmull(..te_left, stroke: 1.25pt + bad)
  catmull(..te_right, stroke: 1.25pt + okc)

  circle((5.20, 2.35), radius: 0.08, fill: okc, stroke: none)
  content((5.20, 2.68), anchor: "south", tiny(text(fill: okc)[经典最优容量]))

  content((2.65, 4.65), anchor: "west", tiny[欠拟合（高偏差）])
  content((9.40, 4.90), anchor: "east", tiny(text(fill: bad)[过拟合方差尖峰]))
  content((13.90, 2.48), anchor: "center",
    tiny(text(fill: okc)[最小范数隐式正则二次下降]))
})
