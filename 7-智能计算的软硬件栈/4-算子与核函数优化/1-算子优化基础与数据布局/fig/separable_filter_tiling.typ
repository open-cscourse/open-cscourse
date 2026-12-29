// 7.4.1 二维可分离滤波两遍未融合对比分块片上融合数据流
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 上泳道：两遍未融合方案
  rect((0, 4.05), (17.2, 7.35), radius: 0.16, fill: bg_orange.lighten(45%), stroke: 0.9pt + c_orange)
  content((8.6, 6.92), anchor: "center",
    small(text(fill: c_orange)[两遍未融合方案（$1024 times 1024, K=5$，片外总流量 16.84 MB）]))

  box_node(draw, (0.4, 4.45), (3.1, 6.35),
    small[片外 HBM\ 输入图像\ $1028 times 1028$], tone: "grey", bg: white)
  line((3.1, 5.40), (3.8, 5.40), stroke: 1.0pt + c_orange, mark: arrow(c_orange))

  box_node(draw, (3.8, 4.55), (6.5, 6.25),
    small[核函数一\ 横向 $1 times 5$\ 行滤波], tone: "orange", bg: white)
  line((6.5, 5.40), (7.2, 5.40), stroke: 1.0pt + c_orange, mark: arrow(c_orange))

  box_node(draw, (7.2, 4.40), (10.7, 6.40),
    small[片外 HBM 暂存 `tmp`\ $1028 times 1024$\ 整写再整读 8.42 MB], tone: "orange")
  line((10.7, 5.40), (11.4, 5.40), stroke: 1.0pt + c_orange, mark: arrow(c_orange))

  box_node(draw, (11.4, 4.55), (14.0, 6.25),
    small[核函数二\ 纵向 $5 times 1$\ 列滤波], tone: "orange", bg: white)
  line((14.0, 5.40), (14.6, 5.40), stroke: 1.0pt + c_orange, mark: arrow(c_orange))

  box_node(draw, (14.6, 4.45), (16.8, 6.35),
    small[片外 HBM\ 输出图像\ $1024 times 1024$], tone: "grey", bg: white)

  // 下泳道：分块片上融合方案
  rect((0, 0.15), (17.2, 3.65), radius: 0.16, fill: bg_green.lighten(45%), stroke: 0.9pt + c_green)
  content((8.6, 3.22), anchor: "center",
    small(text(fill: c_green)[分块片上融合方案（$32 times 32$ 输出分块，片外总流量降至 9.50 MB，削减 43.6%）]))

  box_node(draw, (0.4, 0.55), (3.8, 2.65),
    small[片外 HBM 按块读取\ 含光环输入子块\ $36 times 36$], tone: "grey", bg: white)
  line((3.8, 1.60), (4.6, 1.60), stroke: 1.1pt + c_green, mark: arrow(c_green))

  box_node(draw, (4.6, 0.45), (12.8, 2.75),
    small[片上共享内存 SRAM（单块仅占 9.56 KiB）\ 横向 $1 times 5$ 写入 $36 times 32$ 片上暂存区\ 原地紧接完成纵向 $5 times 1$ 列滤波],
    tone: "green")
  line((12.8, 1.60), (13.6, 1.60), stroke: 1.1pt + c_green, mark: arrow(c_green))

  box_node(draw, (13.6, 0.55), (16.8, 2.65),
    small[片外 HBM 写回\ 输出子块 $32 times 32$\ 无中间图落盘], tone: "blue", bg: white)
})
