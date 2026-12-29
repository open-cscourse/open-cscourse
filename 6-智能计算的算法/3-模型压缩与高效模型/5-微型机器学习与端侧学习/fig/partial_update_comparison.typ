// 四类端侧微调策略的前向激活缓存与反向传播范围对比
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  content((1.55, 5.75), small[更新策略])
  content((4.45, 5.75), small[浅层 1])
  content((7.15, 5.75), small[中层 2])
  content((9.85, 5.75), small[深层 3])
  content((12.45, 5.75), small[分类头])
  content((15.55, 5.75), small[训练 SRAM 账本])

  // 行 1：全量微调
  card(draw, (0.1, 4.40), (3.0, 5.30), small[全量参数微调], bg: grey_f, c: grey_s)
  card(draw, (3.25, 4.40), (5.65, 5.30), small[调 $W_1$ 存 $x_1$], bg: orange_f, c: orange_s)
  card(draw, (5.95, 4.40), (8.35, 5.30), small[调 $W_2$ 存 $x_2$], bg: orange_f, c: orange_s)
  card(draw, (8.65, 4.40), (11.05, 5.30), small[调 $W_3$ 存 $x_3$], bg: orange_f, c: orange_s)
  card(draw, (11.35, 4.40), (13.55, 5.30), small[存 $x_4$], bg: orange_f, c: orange_s)
  card(draw, (13.85, 4.40), (17.4, 5.30), small[371 KB 严重越界], bg: orange_f, c: orange_s)

  // 行 2：仅微调分类头
  card(draw, (0.1, 3.15), (3.0, 4.05), small[仅调末端分类头], bg: grey_f, c: grey_s)
  card(draw, (3.25, 3.15), (5.65, 4.05), small[冻结免存], bg: grey_f, c: grey_s)
  card(draw, (5.95, 3.15), (8.35, 4.05), small[冻结免存], bg: grey_f, c: grey_s)
  card(draw, (8.65, 3.15), (11.05, 4.05), small[冻结免存], bg: grey_f, c: grey_s)
  card(draw, (11.35, 3.15), (13.55, 4.05), small[存 $x_4$], bg: blue_f, c: blue_s)
  card(draw, (13.85, 3.15), (17.4, 4.05), small[2 KB 表征失配], bg: white, c: grey_s)

  // 行 3：仅微调偏置项
  card(draw, (0.1, 1.90), (3.0, 2.80), small[仅调全网偏置], bg: grey_f, c: grey_s)
  card(draw, (3.25, 1.90), (5.65, 2.80), small[调 $b_1$ 存掩码], bg: orange_f, c: orange_s)
  card(draw, (5.95, 1.90), (8.35, 2.80), small[调 $b_2$ 存掩码], bg: orange_f, c: orange_s)
  card(draw, (8.65, 1.90), (11.05, 2.80), small[调 $b_3$ 存掩码], bg: orange_f, c: orange_s)
  card(draw, (11.35, 1.90), (13.55, 2.80), small[存 $x_4$], bg: blue_f, c: blue_s)
  card(draw, (13.85, 1.90), (17.4, 2.80), small[浅层掩码 42 KB], bg: orange_f, c: orange_s)

  // 行 4：稀疏层与稀疏通道
  card(draw, (0.1, 0.65), (3.0, 1.55), small[稀疏层与通道], bg: green_f, c: green_s)
  card(draw, (3.25, 0.65), (5.65, 1.55), small[截断免反传], bg: grey_f, c: grey_s)
  card(draw, (5.95, 0.65), (8.35, 1.55), small[仅调偏置 $b_2$], bg: blue_f, c: blue_s)
  card(draw, (8.65, 0.65), (11.05, 1.55), small[存切片 $x_(3,S)$], bg: green_f, c: green_s)
  card(draw, (11.35, 0.65), (13.55, 1.55), small[存 $x_4$], bg: blue_f, c: blue_s)
  card(draw, (13.85, 0.65), (17.4, 1.55), small[55 KB 高迁移精度], bg: green_f, c: green_s)
})
