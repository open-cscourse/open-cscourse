// 图 2：RAW 数据冒险与 EX/MEM、MEM/WB 双级旁路通路。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 三个级间寄存器柱
  unit(draw, (0.0, 2.00), (1.60, 4.80), [*ID/EX*\ #tiny[val1 / val2\ rs1 / rs2]], new: true, w: 0.85pt)
  unit(draw, (8.30, 2.00), (9.90, 4.80), [*EX/MEM*\ #tiny[alu_result\ rd]], new: true, w: 0.85pt)
  unit(draw, (11.60, 2.00), (13.20, 4.80), [*MEM/WB*\ #tiny[write_val\ rd]], new: true, w: 0.85pt)

  // 两个 3 选 1 旁路多路器
  unit(draw, (2.95, 3.70), (4.55, 4.75), [*MuxA*\ #tiny[选 rs1]], bg: grey.lighten(30%), c: ink)
  unit(draw, (2.95, 2.15), (4.55, 3.20), [*MuxB*\ #tiny[选 rs2]], bg: grey.lighten(30%), c: ink)

  // EX 级 ALU
  unit(draw, (5.65, 2.45), (7.35, 4.45), [*ALU*\ #tiny[运算与\ 分支比较]], bg: white, c: ink, w: 0.9pt)

  // 主通道连线
  line((1.60, 4.22), (2.95, 4.22), stroke: 0.85pt + ink, mark: arrow(ink))
  line((1.60, 2.68), (2.95, 2.68), stroke: 0.85pt + ink, mark: arrow(ink))
  line((4.55, 4.22), (5.65, 3.90), stroke: 0.85pt + ink, mark: arrow(ink))
  line((4.55, 2.68), (5.65, 3.00), stroke: 0.85pt + ink, mark: arrow(ink))
  line((7.35, 3.45), (8.30, 3.45), stroke: 0.85pt + ink, mark: arrow(ink))
  line((9.90, 3.45), (11.60, 3.45), stroke: 0.85pt + ink, mark: arrow(ink))

  // EX/MEM -> EX 旁路（优先级 1，青蓝色）
  line((9.10, 4.80), (9.10, 5.45), (3.45, 5.45), (3.45, 4.75), stroke: 0.95pt + accent, mark: arrow(accent))
  line((3.45, 5.45), (2.35, 5.45), (2.35, 2.95), (2.95, 2.95), stroke: 0.95pt + accent, mark: arrow(accent))
  content((6.30, 5.70), anchor: "center", tiny(text(fill: accent)[*优先级 1：EX/MEM 旁路（距离 1 ALU 结果）*]))

  // MEM/WB -> EX 旁路（优先级 2，琥珀色）
  line((12.40, 4.80), (12.40, 6.15), (4.05, 6.15), (4.05, 4.75), stroke: 0.95pt + amber, mark: arrow(amber))
  line((4.05, 6.15), (2.05, 6.15), (2.05, 2.40), (2.95, 2.40), stroke: 0.95pt + amber, mark: arrow(amber))
  content((8.20, 6.40), anchor: "center", tiny(text(fill: amber)[*优先级 2：MEM/WB 旁路（距离 2 ALU 或 LW 载入结果）*]))

  // 底部旁路控制单元
  unit(draw, (2.40, 0.40), (11.00, 1.45),
    [*旁路控制单元（Forwarding Unit）*\ #tiny[比较 EX/MEM.rd 与 MEM/WB.rd 是否命中 ID/EX.rs1/rs2，且 rd != x0]],
    bg: accent.lighten(93%), c: accent, w: 0.85pt)

  line((9.10, 2.00), (9.10, 1.45), stroke: (paint: accent, thickness: 0.75pt, dash: "dashed"), mark: arrow(accent))
  line((12.40, 2.00), (12.40, 0.92), (11.00, 0.92), stroke: (paint: amber, thickness: 0.75pt, dash: "dashed"), mark: arrow(amber))
  line((3.75, 1.45), (3.75, 2.15), stroke: 0.8pt + accent, mark: arrow(accent))
})
