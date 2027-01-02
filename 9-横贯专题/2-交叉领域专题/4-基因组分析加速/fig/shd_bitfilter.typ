// 平移汉明距离（SHD）零假阴性位并行预比对过滤流水线
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 7.2), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 6.75), anchor: "center", [平移汉明距离（SHD）零假阴性位并行预过滤与硬件演进])

  // 上半部主流水线
  boxnode(draw, (0.4, 3.65), (3.5, 6.1),
    small(text(fill: blue)[候选序列对\ 读段 $R$ 与参考 $T$\ 容错上限 $e$]),
    bg: blue_bg, c: blue)
  line((3.5, 4.88), (4.1, 4.88), stroke: 0.85pt + blue, mark: arrow(blue))

  boxnode(draw, (4.1, 3.65), (8.1, 6.1),
    small(text(fill: blue)[$2e + 1$ 条平移异或\ $d in [-e, +e]$ 得 $H_d$\ 捕获插入与缺失偏移]),
    bg: blue_bg, c: blue)
  line((8.1, 4.88), (8.7, 4.88), stroke: 0.85pt + orange, mark: arrow(orange))

  boxnode(draw, (8.7, 3.65), (12.8, 6.1),
    small(text(fill: orange)[短零游程消除\ `101`→`111` `1001`→`1111`\ 剔除随机巧合伪零]),
    bg: orange_bg, c: orange)
  line((12.8, 4.88), (13.4, 4.88), stroke: 0.85pt + green, mark: arrow(green))

  boxnode(draw, (13.4, 3.65), (17.2, 6.1),
    small(text(fill: green)[跨带按位与与计数\ `POPCNT` $<= e(1+s_"max")$\ 零漏报筛除逾 98%]),
    bg: green_bg, c: green)

  // 下半部硬件演进分支
  line((10.75, 3.65), (10.75, 2.75), stroke: 0.8pt + slate, mark: arrow(slate))
  line((10.75, 2.75), (4.6, 2.75), stroke: 0.8pt + slate)
  line((4.6, 2.75), (4.6, 2.45), stroke: 0.8pt + slate, mark: arrow(slate))
  line((10.75, 2.75), (13.0, 2.75), stroke: 0.8pt + slate)
  line((13.0, 2.75), (13.0, 2.45), stroke: 0.8pt + slate, mark: arrow(slate))

  boxnode(draw, (0.4, 0.45), (8.6, 2.45),
    small(text(fill: accent)[FPGA 查找表演进（GateKeeper / Shouji）\ 单拍 6 输入 LUT 扫描滑动局部邻域窗口，再降假阳性]),
    bg: white, c: accent)

  boxnode(draw, (9.0, 0.45), (17.2, 2.45),
    small(text(fill: purple)[长读长迷宫路由演进（SneakySnake）\ 失配矩阵化为芯片单网避障布线，高错误率仍高速]),
    bg: purple_bg, c: purple)
})
