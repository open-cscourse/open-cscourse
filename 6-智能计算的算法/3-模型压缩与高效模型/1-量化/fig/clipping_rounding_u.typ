// 动态范围截断误差与阶梯舍入误差的 U 型权衡及最优校准阈值。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧坐标面板
  rect((0, 0), (10.50, 6.20), radius: 0.14, fill: slt_bg, stroke: 0.8pt + slt_s)
  content((5.25, 5.74), anchor: "center", small[*截断误差与阶梯舍入误差的 U 型权衡曲线*])

  let ox = 1.55
  let oy = 1.10
  let aw = 8.10
  let ah = 4.05
  line((ox, oy), (ox + aw, oy), stroke: 0.85pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ah), stroke: 0.85pt + ink, mark: arrow(ink))
  content((ox + aw / 2, 0.36), anchor: "center", tiny[截断阈值 $alpha$（量化覆盖区间 $[-alpha, +alpha]$）])
  content((0.76, oy + ah - 0.35), anchor: "center", tiny[均方\ 误差])

  // 1. 截断误差曲线（橙色虚线，随 alpha 增大急剧下降）
  bezier((ox + 0.55, oy + 3.45), (ox + 3.60, oy + 0.52), (ox + 1.45, oy + 1.60), (ox + 2.55, oy + 0.75),
    stroke: (paint: org_s, thickness: 1.05pt, dash: "dashed"))
  bezier((ox + 3.60, oy + 0.52), (ox + 7.55, oy + 0.10), (ox + 4.80, oy + 0.25), (ox + 6.20, oy + 0.13),
    stroke: (paint: org_s, thickness: 1.05pt, dash: "dashed"))
  content((ox + 1.65, oy + 2.85), anchor: "west", tiny(text(fill: org_s)[尾部截断误差]))

  // 2. 阶梯舍入误差曲线（蓝色点划线，s^2 / 12 随 alpha 增大上升）
  bezier((ox + 0.55, oy + 0.16), (ox + 7.55, oy + 3.15), (ox + 3.30, oy + 0.55), (ox + 5.75, oy + 1.85),
    stroke: (paint: blue_s, thickness: 1.05pt, dash: "densely-dotted"))
  content((ox + 4.85, oy + 0.95), anchor: "west", tiny(text(fill: blue_s)[舍入误差 $s^2 / 12$]))

  // 3. 总均方误差 U 型实线（绿色粗线，谷底在 alpha* = ox + 3.60）
  bezier((ox + 0.55, oy + 3.62), (ox + 3.60, oy + 1.08), (ox + 1.50, oy + 1.92), (ox + 2.65, oy + 1.12),
    stroke: 1.35pt + grn_s)
  bezier((ox + 3.60, oy + 1.08), (ox + 7.55, oy + 3.26), (ox + 4.65, oy + 1.12), (ox + 6.05, oy + 2.02),
    stroke: 1.35pt + grn_s)
  content((ox + 5.65, oy + 3.05), anchor: "east", tiny(text(fill: grn_s)[*总重构误差*]))

  // 最优校准点 alpha*
  let ax = ox + 3.60
  line((ax, oy), (ax, oy + 1.08), stroke: (paint: grn_s, thickness: 0.9pt, dash: "dashed"))
  circle((ax, oy + 1.08), radius: 0.11, fill: grn_s, stroke: none)
  content((ax, oy - 0.08), anchor: "north", tiny(text(fill: grn_s)[*最优阈值 $alpha^*$*]))

  // 右侧三段物理机制说明卡（宽裕尺寸 5.50 x 1.80）
  unit(draw, (10.95, 4.30), (16.65, 6.20),
    tiny[#text(fill: org_s)[*过窄区间（$alpha < alpha^*$）*] \ 超界尾部元素被强行削平 \ 饱和截断失真主导误差],
    bg: org_bg, c: org_s, w: 0.8pt)

  unit(draw, (10.95, 2.15), (16.65, 4.05),
    tiny[#text(fill: grn_s)[*校准平衡点（$alpha = alpha^*$）*] \ 削去极少数异常离群毛刺 \ 令总重构均方误差最小],
    bg: grn_bg, c: grn_s, w: 0.85pt)

  unit(draw, (10.95, 0.00), (16.65, 1.90),
    tiny[#text(fill: blue_s)[*过宽区间（$alpha > alpha^*$）*] \ 极值撑宽全局缩放步长 $s$ \ 常规元素阶梯舍入恶化],
    bg: blue_bg, c: blue_s, w: 0.8pt)
})
