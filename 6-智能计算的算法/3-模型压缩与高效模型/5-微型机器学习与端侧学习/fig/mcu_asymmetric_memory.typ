// 微控制器的非对称片上存储体系与浅层激活溢出账本
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左：片上只读闪存 Flash
  rect((0.0, 0.2), (6.0, 6.2), radius: 0.16, fill: grey_f, stroke: 0.85pt + grey_s)
  content((3.0, 5.75), [片上只读闪存 Flash（1024 KB）])
  card(draw, (0.4, 4.1), (5.6, 5.2), small[裸机固件与算子代码（110 KB）], bg: blue_f, c: blue_s)
  card(draw, (0.4, 2.1), (5.6, 3.85), [INT8 静态冻结权重（520 KB）\ 运行期只读不可随机改写], bg: blue_f, c: blue_s)
  card(draw, (0.4, 0.55), (5.6, 1.80), small[剩余可用容量（394 KB）\ 量化模型权重可轻松装入], bg: green_f, c: green_s)

  // 中：裸机微控制器核
  card(draw, (6.7, 2.2), (10.3, 4.4), [裸机处理器核\ Cortex-M7\ 无片外 DRAM], bg: grey_f, c: grey_s, w: 1.0pt)
  line((6.02, 3.3), (6.68, 3.3), stroke: 0.9pt + blue_s, mark: arrow(blue_s))
  line((10.32, 3.55), (11.18, 3.55), stroke: 0.9pt + orange_s, mark: arrow(orange_s))
  line((11.18, 3.05), (10.32, 3.05), stroke: 0.9pt + orange_s, mark: arrow(orange_s))

  // 右：片上读写 SRAM 与浅层溢出对比
  rect((11.2, 0.2), (17.5, 6.2), radius: 0.16, fill: grey_f, stroke: 0.85pt + grey_s)
  content((14.35, 5.75), [片上读写 SRAM（320 KB 硬顶）])
  card(draw, (11.6, 3.45), (17.1, 5.2), [浅层单块瞬时激活（约 2800 KB）\ 160×160×96 扩张图加残差张量], bg: orange_f, c: orange_s)
  line((11.45, 2.90), (17.25, 2.90), stroke: (paint: orange_s, thickness: 1.0pt, dash: "dashed"))
  content((14.35, 2.52), small[#text(fill: orange_s)[片上 SRAM 物理硬上限 320 KB]])
  card(draw, (11.6, 0.55), (17.1, 2.05), small[调用栈与可用激活区（≤ 320 KB）\ 单层峰值激活超出上限 8 倍以上], bg: white, c: orange_s)
})
