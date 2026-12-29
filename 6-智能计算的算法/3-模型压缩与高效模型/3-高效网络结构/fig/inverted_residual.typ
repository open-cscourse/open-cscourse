// 经典沙漏形残差瓶颈与倒置残差线性瓶颈及可选双槽位结构对照。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：经典沙漏形残差瓶颈
  rect((0, 0), (7.45, 6.65), radius: 0.16, fill: slt_bg, stroke: 0.85pt + slt_s)
  content((3.72, 6.22), anchor: "center", small[经典沙漏形残差瓶颈])

  box_node(draw, (0.85, 4.70), (6.95, 5.70), small[宽通道输入 $256$ 维], bg: org_bg, c: org_s)
  line((3.90, 4.70), (3.90, 4.10), stroke: 0.85pt + ink, mark: arrow(ink))
  box_node(draw, (1.35, 2.55), (6.45, 4.10), small[$1 times 1$ 降维至 $64$ 维\ $3 times 3$ 空间卷积 + ReLU], bg: white, c: slt_s)
  line((3.90, 2.55), (3.90, 1.95), stroke: 0.85pt + ink, mark: arrow(ink))
  box_node(draw, (0.85, 0.90), (6.95, 1.95), small[$1 times 1$ 升回 $256$ 维 + ReLU], bg: org_bg, c: org_s)

  // 左侧宽通道跨块残差捷径
  line((0.85, 5.20), (0.38, 5.20), (0.38, 1.42), (0.85, 1.42), stroke: 0.95pt + org_s, mark: arrow(org_s))
  content((3.72, 0.42), anchor: "center", tiny[宽通道跨块驻留占用片外内存])

  // 右栏：倒置残差线性瓶颈
  rect((7.95, 0), (16.20, 6.65), radius: 0.16, fill: slt_bg, stroke: 0.9pt + grn_s)
  content((12.08, 6.22), anchor: "center", small[倒置残差线性瓶颈（MBConv 与 UIB）])

  box_node(draw, (9.65, 4.70), (15.05, 5.70), small[窄瓶颈输入 $C = 24$ 维], bg: blue_bg, c: blue_s)
  line((12.35, 4.70), (12.35, 4.10), stroke: 0.85pt + grn_s, mark: arrow(grn_s))
  box_node(draw, (8.80, 2.55), (15.80, 4.10), small[$1 times 1$ 升维至 $t C = 144$ 维 + ReLU6\ $3 times 3$ 逐通道滤波（UIB 可选双槽位）], bg: grn_bg, c: grn_s)
  line((12.35, 2.55), (12.35, 1.95), stroke: 0.85pt + blue_s, mark: arrow(blue_s))
  box_node(draw, (9.15, 0.90), (15.55, 1.95), small[$1 times 1$ 纯线性降回 $24$ 维（无激活）], bg: blue_bg, c: blue_s)

  // 右栏窄通道跨块残差捷径
  line((9.65, 5.20), (8.35, 5.20), (8.35, 1.42), (9.15, 1.42), stroke: 0.95pt + blue_s, mark: arrow(blue_s))
  content((12.08, 0.42), anchor: "center", tiny[保护低维流形，跨块激活内存降至 $1 / t$])
})
