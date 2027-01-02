// 图4：(10, 4) 里德-所罗门纠删码矩阵重构与三副本容量/带宽权衡
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上半部：(10, 4) 擦除重构流程
  rect((0, 4.35), (17.8, 8.2), radius: 0.14, fill: slate_bg, stroke: 0.75pt + accent)
  content((8.9, 7.75), anchor: "center", text(fill: accent)[$(10, 4)$ 里德-所罗门纠删码擦除重构])

  boxnode(draw, (0.4, 5.05), (4.6, 7.1),
    small(text(fill: blue)[原始 $k = 10$ 分片\ $D_0, D_1, dots, D_9$]),
    bg: blue_bg, c: blue)
  line((4.6, 6.08), (5.5, 6.08), stroke: 0.85pt + blue, mark: arrow(blue))

  boxnode(draw, (5.5, 5.05), (11.3, 7.1),
    small[左乘柯西矩阵 $G = [I_10; C]$\ 存 10 数据 + 4 校验盘\ 任毁 $m = 4$ 盘留 10 盘],
    bg: orange_bg, c: orange)
  line((11.3, 6.08), (12.2, 6.08), stroke: 0.85pt + green, mark: arrow(green))

  boxnode(draw, (12.2, 5.05), (17.4, 7.1),
    small(text(fill: green)[任取 10 存活分片\ 高斯消元求 $G_"surv"^(-1)$\ 逐字节还原]),
    bg: green_bg, c: green)

  content((8.9, 4.62), anchor: "center", tiny(text(fill: slate)[掉盘位置已知（擦除），$d_min >= m + 1$ 即可恢复任意 $m$ 盘]))

  // 下半部：100 PB 对象池两种方案对比
  rect((0, 0.0), (17.8, 3.85), radius: 0.14, fill: white, stroke: 0.75pt + border)
  content((8.9, 3.45), anchor: "center", text(fill: accent)[100 PB 存储池：三副本对比 $(10, 4)$ 纠删码])

  // 左卡：三副本
  boxnode(draw, (0.5, 0.45), (8.6, 3.0),
    small[三副本（热数据低延迟）\ 裸容量：300 PB（3.0 倍）\ 容错：最多坏 2 盘\ 重建流量：1 倍拷贝],
    bg: orange_bg, c: orange)

  // 右卡：(10, 4) 纠删码
  boxnode(draw, (9.2, 0.45), (17.3, 3.0),
    small[$(10, 4)$ 纠删码（温冷归档）\ 裸容量：140 PB（1.4 倍，省 160 PB）\ 容错：任坏 4 盘不丢数据\ 重建流量：10 倍跨盘读],
    bg: green_bg, c: green)
})
