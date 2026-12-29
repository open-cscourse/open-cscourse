// 9.1.3 口令加盐内存困难哈希与显存带宽屋顶线抗离线破解。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上排：脆弱无盐快速哈希
  rect((0.0, 4.1), (17.2, 7.3), radius: 0.16, fill: orange_f.lighten(55%), stroke: 0.85pt + orange_s)
  content((8.6, 6.8), anchor: "center", text(fill: orange_s)[无盐单轮 SHA-256 快速哈希（纯算力受限）])

  boxnode(draw, (0.4, 4.5), (5.3, 6.3),
    [同口令生成相同摘要 \ #small[彩虹表一次查表击穿]],
    bg: white, c: orange_s)

  boxnode(draw, (6.1, 4.5), (11.1, 6.3),
    [纯核内寄存器位运算 \ #small[零片外显存带宽占用]],
    bg: white, c: orange_s)

  boxnode(draw, (11.9, 4.5), (16.8, 6.3),
    [单卡算力上限试探 \ #small[200 亿次/秒]],
    bg: orange_f, c: orange_s)

  line((5.3, 5.4), (6.1, 5.4), stroke: 0.85pt + orange_s, mark: arrow(orange_s))
  line((11.1, 5.4), (11.9, 5.4), stroke: 0.85pt + orange_s, mark: arrow(orange_s))

  // 下排：稳健独立盐加 Argon2id 内存困难哈希
  rect((0.0, 0.0), (17.2, 3.3), radius: 0.16, fill: green_f.lighten(55%), stroke: 0.85pt + green_s)
  content((8.6, 2.8), anchor: "center", text(fill: green_s)[128 位独立随机盐加 Argon2id（显存带宽受限）])

  boxnode(draw, (0.4, 0.4), (5.3, 2.2),
    [每户独立高熵随机盐 \ #small[废除预计算彩虹表]],
    bg: white, c: blue_s)

  boxnode(draw, (6.1, 0.4), (11.1, 2.2),
    [64 MiB 动态工作矩阵 \ #small[4 轮扫描搬运 0.5 GiB]],
    bg: blue_f, c: blue_s)

  boxnode(draw, (11.9, 0.4), (16.8, 2.2),
    [3200 GiB/s 带宽封顶 \ #small[压至 6400 次/秒]],
    bg: green_f, c: green_s)

  line((5.3, 1.3), (6.1, 1.3), stroke: 0.85pt + blue_s, mark: arrow(blue_s))
  line((11.1, 1.3), (11.9, 1.3), stroke: 0.85pt + green_s, mark: arrow(green_s))

  // 右侧减速对比箭头
  line((14.35, 4.5), (14.35, 3.3), stroke: (paint: blue_s, thickness: 0.9pt, dash: "dashed"), mark: arrow(blue_s))
  content((14.1, 3.7), anchor: "east", small(text(fill: blue_s)[离线猜测减速 312.5 万倍]))
})
