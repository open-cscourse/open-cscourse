// 图 3：三类参数高效微调结构与线上推理代价对比
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左列：串联瓶颈 Adapter
  rect((0, 0), (5.5, 6.2), radius: 0.14, fill: white, stroke: 0.8pt + orange_s)
  content((2.75, 5.72), anchor: "center", small[串联瓶颈 Adapter])

  box_node(draw, (0.4, 4.20), (5.1, 5.20),
    tiny[冻结主干线性层 $W_0 x$], fill_c: slate_f, stroke_c: slate_s, w: 0.75pt)
  line((2.75, 4.20), (2.75, 3.75), stroke: 0.75pt + orange_s, mark: arrow(orange_s))
  box_node(draw, (0.4, 2.35), (5.1, 3.70),
    tiny[串联降维、激活 $sigma$ 与升维 \ 含非线性激活无法合并],
    fill_c: orange_f, stroke_c: orange_s, w: 0.75pt)
  line((2.75, 2.35), (2.75, 1.90), stroke: 0.75pt + orange_s, mark: arrow(orange_s))
  box_node(draw, (0.4, 0.45), (5.1, 1.85),
    tiny[加深网络串行路径 \ 增加线上解码核函数延迟],
    fill_c: slate_f, stroke_c: slate_s, w: 0.75pt)

  // 中列：前缀调优 Prefix-Tuning
  rect((6.05, 0), (11.55, 6.2), radius: 0.14, fill: white, stroke: 0.8pt + blue_s)
  content((8.8, 5.72), anchor: "center", small[前缀调优 Prefix-Tuning])

  box_node(draw, (6.45, 4.20), (11.15, 5.20),
    tiny[前端拼接可训前缀 $P_K, P_V$], fill_c: blue_f, stroke_c: blue_s, w: 0.75pt)
  line((8.8, 4.20), (8.8, 3.75), stroke: 0.75pt + blue_s, mark: arrow(blue_s))
  box_node(draw, (6.45, 2.35), (11.15, 3.70),
    tiny[冻结注意力层联合计算 \ $[P_K ; K]$ 与 $[P_V ; V]$],
    fill_c: slate_f, stroke_c: slate_s, w: 0.75pt)
  line((8.8, 2.35), (8.8, 1.90), stroke: 0.75pt + blue_s, mark: arrow(blue_s))
  box_node(draw, (6.45, 0.45), (11.15, 1.85),
    tiny[挤占有效上下文窗口 \ 增加每步键值缓存读取],
    fill_c: slate_f, stroke_c: slate_s, w: 0.75pt)

  // 右列：并联低秩适配 LoRA
  rect((12.1, 0), (17.6, 6.2), radius: 0.14, fill: white, stroke: 0.8pt + green_s)
  content((14.85, 5.72), anchor: "center", small[并联低秩适配 LoRA])

  box_node(draw, (12.5, 4.20), (17.2, 5.20),
    tiny[冻结 $W_0 x$ 并联 $alpha / r B (A x)$], fill_c: blue_f, stroke_c: blue_s, w: 0.75pt)
  line((14.85, 4.20), (14.85, 3.75), stroke: 0.75pt + green_s, mark: arrow(green_s))
  box_node(draw, (12.5, 2.35), (17.2, 3.70),
    tiny[纯线性旁路离线原位合并 \ $W_"merged" = W_0 + alpha / r B A$],
    fill_c: green_f, stroke_c: green_s, w: 0.75pt)
  line((14.85, 2.35), (14.85, 1.90), stroke: 0.75pt + green_s, mark: arrow(green_s))
  box_node(draw, (12.5, 0.45), (17.2, 1.85),
    tiny[推理计算图与基座一致 \ 严格零额外延迟与显存],
    fill_c: green_f, stroke_c: green_s, w: 0.75pt)
})
