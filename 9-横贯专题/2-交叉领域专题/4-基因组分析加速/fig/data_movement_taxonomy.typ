// 基因组分析端到端三大瓶颈墙与跨层加速器谱系
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 7.1), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 6.65), anchor: "center", [基因组分析三大瓶颈墙与跨层加速器谱系])

  // 第一列：算力墙
  boxnode(draw, (0.4, 3.8), (5.6, 6.05),
    small(text(fill: redc)[算力复杂度墙\ 逾 95% 假候选涌入\ $O(m \cdot n)$ 二维 DP]),
    bg: red_bg, c: redc)
  line((3.0, 3.8), (3.0, 2.8), stroke: 0.85pt + blue, mark: arrow(blue))
  content((4.3, 3.3), anchor: "center", tiny(text(fill: blue)[位并行 / 脉动]))
  boxnode(draw, (0.4, 0.45), (5.6, 2.8),
    small(text(fill: blue)[算力层协同\ SHD / SneakySnake 过滤\ Myers 位向量与脉动阵列]),
    bg: blue_bg, c: blue)

  // 第二列：数据搬运墙
  boxnode(draw, (6.2, 3.8), (11.4, 6.05),
    small(text(fill: orange)[数据搬运墙\ 300 GiB 跨 PCIe / DRAM\ 搬运耗电占逾六成]),
    bg: orange_bg, c: orange)
  line((8.8, 3.8), (8.8, 2.8), stroke: 0.85pt + green, mark: arrow(green))
  content((10.1, 3.3), anchor: "center", tiny(text(fill: green)[计算推近数据]))
  boxnode(draw, (6.2, 0.45), (11.4, 2.8),
    small(text(fill: green)[近内存与存储内拦截\ HBM GRIM-Filter 初筛\ SSD GenStore 盘内过滤]),
    bg: green_bg, c: green)

  // 第三列：文本转换延迟墙
  boxnode(draw, (12.0, 3.8), (17.2, 6.05),
    small(text(fill: purple)[文本转换延迟墙\ 神经碱基识别排队数秒\ 错失弹出窗口]),
    bg: purple_bg, c: purple)
  line((14.6, 3.8), (14.6, 2.8), stroke: 0.85pt + accent, mark: arrow(accent))
  content((15.9, 3.3), anchor: "center", tiny(text(fill: accent)[跳过文本直配]))
  boxnode(draw, (12.0, 0.45), (17.2, 2.8),
    small(text(fill: accent)[传感层原始信号闭环\ RawHash 量化信号哈希\ 0.40 s 反转电压富集]),
    bg: blue_bg, c: accent)

  // 横向瓶颈转移箭头
  line((5.6, 4.92), (6.2, 4.92), stroke: 0.85pt + slate, mark: arrow(slate))
  line((11.4, 4.92), (12.0, 4.92), stroke: 0.85pt + slate, mark: arrow(slate))
})
