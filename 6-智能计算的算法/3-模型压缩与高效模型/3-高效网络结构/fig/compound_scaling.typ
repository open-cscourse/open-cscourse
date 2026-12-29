// 单维模型缩放精度饱和与 EfficientNet 三维复合缩放定律对照。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧曲线面板
  rect((0, 0), (9.50, 6.20), radius: 0.16, fill: slt_bg, stroke: 0.85pt + slt_s)
  content((4.75, 5.76), anchor: "center", small[单维缩放饱和与三维复合缩放曲线])

  let ox = 1.55
  let oy = 1.05
  let aw = 7.25
  let ah = 4.15
  line((ox, oy), (ox + aw, oy), stroke: 0.85pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ah), stroke: 0.85pt + ink, mark: arrow(ink))
  content((ox + aw / 2, 0.42), anchor: "center", tiny[相对乘加运算量（MACs 倍率）])
  content((0.78, oy + ah - 0.45), anchor: "center", tiny[顶层\ 准确率])

  // 三条单维缩放饱和虚线
  bezier((ox + 0.35, oy + 0.55), (ox + 6.75, oy + 1.85), (ox + 1.80, oy + 1.55), (ox + 4.30, oy + 1.80),
    stroke: (paint: slt_s, thickness: 0.95pt, dash: "dashed"))
  content((ox + 6.75, oy + 1.55), anchor: "east", tiny(text(fill: slt_s)[仅加深 $d$]))

  bezier((ox + 0.35, oy + 0.55), (ox + 6.75, oy + 2.35), (ox + 1.90, oy + 1.85), (ox + 4.30, oy + 2.30),
    stroke: (paint: blue_s, thickness: 0.95pt, dash: "densely-dotted"))
  content((ox + 6.75, oy + 2.10), anchor: "east", tiny(text(fill: blue_s)[仅加宽 $w$]))

  bezier((ox + 0.35, oy + 0.55), (ox + 6.75, oy + 2.85), (ox + 2.00, oy + 2.15), (ox + 4.40, oy + 2.80),
    stroke: (paint: org_s, thickness: 0.95pt, dash: "dashed"))
  content((ox + 6.75, oy + 2.60), anchor: "east", tiny(text(fill: org_s)[仅提分辨率 $r$]))

  // 复合缩放帕累托实线
  bezier((ox + 0.35, oy + 0.55), (ox + 6.75, oy + 3.85), (ox + 2.10, oy + 2.45), (ox + 4.50, oy + 3.45),
    stroke: 1.35pt + grn_s)
  circle((ox + 0.35, oy + 0.55), radius: 0.10, fill: grn_s, stroke: none)
  circle((ox + 3.15, oy + 2.66), radius: 0.10, fill: grn_s, stroke: none)
  circle((ox + 6.75, oy + 3.85), radius: 0.10, fill: grn_s, stroke: none)
  content((ox + 4.85, oy + 3.72), anchor: "east", tiny(text(fill: grn_s)[复合缩放]))

  // 右侧公式与物理耦合卡片
  box_node(draw, (9.95, 3.30), (16.05, 6.20), small[协同缩放幂次定律\ $d = alpha^phi, quad w = beta^phi, quad r = gamma^phi$\ 算力倍率 $(alpha dot beta^2 dot gamma^2)^phi approx 2^phi$], bg: grn_bg, c: grn_s)
  box_node(draw, (9.95, 0.00), (16.05, 2.90), small[三维物理耦合机理\ 高分辨率需更深层扩感受野\ 并同步加宽通道纳细粒度纹理], bg: blue_bg, c: blue_s)
})
