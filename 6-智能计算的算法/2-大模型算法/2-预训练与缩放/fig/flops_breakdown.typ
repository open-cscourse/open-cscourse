#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上排：一前两反算力分解
  card(draw, (0.0, 3.55), (5.20, 5.75),
    [前向传播\ 主干线性层 $2 N$\ 自注意力 $4 L S d$],
    bg: blue_f, st: blue_s)

  content((5.65, 4.65), anchor: "center", text(size: 11pt)[$+$])

  card(draw, (6.10, 3.55), (11.60, 5.75),
    [反向传播（前向两倍）\ 激活与权重梯度 $4 N$\ 注意力反向求导 $8 L S d$],
    bg: org_f, st: org_s)

  line((11.75, 4.65), (12.45, 4.65), stroke: 0.9pt + ink, mark: arrow(ink))

  card(draw, (12.50, 3.55), (17.30, 5.75),
    [单词元训练总算力\ $6 N + 12 L S d$\ 常规窗口近似 $6 N$],
    bg: grn_f, st: grn_s)

  // 下排：7B 模型（L=32, d=4096）在不同窗口长度下的算力占比反转
  content((1.90, 2.25), anchor: "center", sm[常规窗口 $S = 2048$])
  card(draw, (4.00, 1.80), (16.28, 2.70), sm[线性层 $6 N$（占 92.3%）], bg: blue_f, st: blue_s, rad: 0.06)
  rect((16.28, 1.80), (17.30, 2.70), fill: org_f, stroke: 0.85pt + org_s)
  content((16.45, 3.05), anchor: "center", sm(text(fill: org_s)[注意力 7.7%]))

  content((1.90, 0.75), anchor: "center", sm[长窗口 $S = 32768$])
  card(draw, (4.00, 0.30), (9.72, 1.20), sm[线性层 $6 N$（43.0%）], bg: blue_f, st: blue_s, rad: 0.06)
  card(draw, (9.72, 0.30), (17.30, 1.20), sm[自注意力 $12 L S d$（占 57.0%，反超线性层）], bg: org_f, st: org_s, rad: 0.06)
})
