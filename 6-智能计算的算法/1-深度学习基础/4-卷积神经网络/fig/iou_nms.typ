// 6.1.4 目标检测边界框交并比（IoU）几何定义与非极大值抑制（NMS）去重流程示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左面板：交并比 IoU 几何定义
  rect((0, 0.10), (5.80, 5.20), radius: 0.12, fill: white, stroke: 0.8pt + ink)
  content((2.90, 4.88), anchor: "center", [*边界框交并比（IoU）几何定义*])

  rect((0.62, 2.25), (3.22, 4.42), fill: accent.lighten(90%), stroke: 1.0pt + accent)
  rect((1.88, 1.62), (4.70, 3.78), fill: warn.lighten(92%), stroke: 1.0pt + warn)
  rect((1.88, 2.25), (3.22, 3.78), fill: accent.lighten(62%), stroke: 1.0pt + ink)

  content((1.24, 4.12), anchor: "center", tiny(text(fill: accent)[*真实框 $A$*]))
  content((4.04, 1.92), anchor: "center", tiny(text(fill: warn)[*预测框 $B$*]))
  content((2.55, 3.02), anchor: "center", align(center, tiny[*交集区域*\ $A inter B$]))
  content((4.95, 4.12), anchor: "center", tiny[并集 $A union B$])

  unit(draw, (0.26, 0.30), (5.54, 1.38),
    align(center)[#tiny[$"IoU"(A, B) = "Area"(A inter B) / "Area"(A union B) in [0, 1]$] \
      #v(2pt)
      #tiny[尺度无关地统一度量定位重合度与重叠冗余]],
    new: true, w: 0.75pt)

  // 右面板：贪心非极大值抑制 NMS 流程
  rect((6.12, 0.10), (13.90, 5.20), radius: 0.12, fill: white, stroke: 0.8pt + ink)
  content((10.01, 4.88), anchor: "center", [*贪心非极大值抑制（NMS）冗余框剔除机制*])

  rect((6.36, 1.60), (9.96, 4.52), radius: 0.08, fill: grey.lighten(45%), stroke: 0.6pt + ink.lighten(40%))
  // 目标甲的三个重叠框
  rect((6.56, 2.94), (8.16, 4.24), fill: none, stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"))
  content((7.84, 4.37), anchor: "center", tiny(text(fill: warn)[0.86]))
  rect((6.80, 2.72), (8.38, 4.02), fill: none, stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"))
  content((7.16, 2.54), anchor: "center", tiny(text(fill: warn)[0.79]))
  rect((6.68, 2.83), (8.28, 4.13), fill: accent.lighten(82%), stroke: 1.2pt + accent)
  content((7.48, 3.48), anchor: "center", tiny(text(fill: accent)[*目标甲 0.94*]))

  // 目标乙的独立高分框
  rect((8.44, 1.74), (9.82, 2.82), fill: ok_col.lighten(84%), stroke: 1.15pt + ok_col)
  content((9.13, 2.28), anchor: "center", tiny(text(fill: ok_col)[*目标乙 0.88*]))

  // 右侧三步迭代筛选
  unit(draw, (10.18, 3.66), (13.68, 4.50),
    tiny[*1. 按类别置信度降序* \ `[0.94, 0.88, 0.86, 0.79]`],
    bg: white, c: ink, w: 0.7pt)
  line((11.93, 3.66), (11.93, 3.44), stroke: 0.7pt + ink, mark: arrow(ink))
  unit(draw, (10.18, 2.62), (13.68, 3.42),
    tiny[*2. 锁定首框 0.94 算 IoU* \ 抑制超阈值框 `0.86` 与 `0.79`],
    bg: warn.lighten(92%), c: warn, w: 0.7pt)
  line((11.93, 2.62), (11.93, 2.40), stroke: 0.7pt + ink, mark: arrow(ink))
  unit(draw, (10.18, 1.60), (13.68, 2.38),
    tiny[*3. 保留独立首框 0.88* \ 输出无冗余框 `[0.94, 0.88]`],
    bg: ok_col.lighten(90%), c: ok_col, w: 0.7pt)

  unit(draw, (6.36, 0.30), (13.68, 1.38),
    align(center)[#tiny[同一目标周边重叠度超过阈值 $"IoU"_"thresh"$ 的次优候选框被剔除] \
      #v(2pt)
      #tiny[低交并比的相邻独立目标框（如目标乙 `0.88`）得以完整保留]],
    new: false, w: 0.7pt)
})
