// 深度压缩三步协同流水与片上缓存驻留收益
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 节点 1 稠密浮点基准
  box_node(draw, (0.0, 2.35), (3.65, 6.20),
    [
      #text(weight: "bold", fill: c_grey)[稠密浮点模型] \
      #v(3pt)
      #small[32 位浮点权重 \ 参数体积 100%]
    ],
    bg: bg_grey, c: c_grey)

  line((3.65, 4.28), (4.30, 4.28), stroke: 0.9pt + c_blue, mark: arrow(c_blue))

  // 节点 2 迭代剪枝
  box_node(draw, (4.30, 2.35), (8.35, 6.20),
    [
      #text(weight: "bold", fill: c_blue)[迭代剪枝重训] \
      #v(3pt)
      #small[剔除约九成冗余连接 \ 相对列间距稀疏索引 \ 体积降至约 10%]
    ],
    bg: bg_blue, c: c_blue)

  line((8.35, 4.28), (9.00, 4.28), stroke: 0.9pt + c_orange, mark: arrow(c_orange))

  // 节点 3 聚类量化
  box_node(draw, (9.00, 2.35), (13.05, 6.20),
    [
      #text(weight: "bold", fill: c_orange)[聚类码本共享] \
      #v(3pt)
      #small[K 均值质心编码权重 \ 累加簇内梯度微调 \ 体积降至约 2.8%]
    ],
    bg: bg_orange, c: c_orange)

  line((13.05, 4.28), (13.70, 4.28), stroke: 0.9pt + c_green, mark: arrow(c_green))

  // 节点 4 霍夫曼编码
  box_node(draw, (13.70, 2.35), (17.60, 6.20),
    [
      #text(weight: "bold", fill: c_green)[霍夫曼熵编码] \
      #v(3pt)
      #small[偏斜频次无损变长码 \ 总压缩 35 至 49 倍 \ 体积降至约 2.1%]
    ],
    bg: bg_green, c: c_green)

  // 底部存储层级收益对比
  box_node(draw, (0.0, 0.0), (8.35, 1.85),
    small[压缩前驻留片外动态内存 \ 受限于带宽与高访存功耗],
    bg: bg_grey, c: c_grey)

  line((8.35, 0.92), (9.00, 0.92), stroke: 0.9pt + c_green, mark: arrow(c_green))

  box_node(draw, (9.00, 0.0), (17.60, 1.85),
    small(text(fill: c_green)[压缩后常驻片上缓存 SRAM \ 零精度损失且大幅降低功耗]),
    bg: bg_green, c: c_green)
})
