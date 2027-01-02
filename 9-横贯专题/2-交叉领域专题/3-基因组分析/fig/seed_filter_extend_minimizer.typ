// 现代读段映射器的种子-过滤-扩展三阶段流水线与最小代表元抽样机制
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 7.8), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 7.42), anchor: "center", [读段映射的种子-过滤-扩展三阶段流水线])

  boxnode(draw, (0.4, 4.4), (5.4, 6.8),
    small(text(fill: blue)[1. 种子定位\ (w, k)-Minimizer\ 或 FM-Index 查表\ 召回约 1000 候选]),
    bg: blue_bg, c: blue)
  line((5.4, 5.6), (6.1, 5.6), stroke: 0.9pt + blue, mark: arrow(blue))

  boxnode(draw, (6.1, 4.4), (11.5, 6.8),
    small(text(fill: orange)[2. 无错杀预过滤\ 鸽巢 e+1 分段\ + q-gram 计数\ 筛除逾 95% 假候选]),
    bg: orange_bg, c: orange)
  line((11.5, 5.6), (12.2, 5.6), stroke: 0.9pt + orange, mark: arrow(orange))

  boxnode(draw, (12.2, 4.4), (17.2, 6.8),
    small(text(fill: green)[3. 带状动态规划\ 仅剩约 20 窗口\ 算 Gotoh 仿射空位\ 输出精确 CIGAR]),
    bg: green_bg, c: green)

  rect((0.4, 0.4), (8.6, 3.85), radius: 0.12, fill: white, stroke: 0.75pt + blue)
  content((4.5, 3.5), anchor: "center", small(text(fill: blue)[(w, k)-Minimizer 稀疏草图]))
  boxnode(draw, (0.8, 2.3), (8.2, 3.1),
    tiny[滑动窗口含 w 个 k-mer，仅取最小哈希者],
    bg: blue_bg, c: blue)
  content((4.5, 1.55), anchor: "center", tiny[索引压缩约 $2 / (w + 1)$，驻存 4–8 GiB])
  content((4.5, 0.88), anchor: "center", tiny(text(fill: green)[长度 $gt.eq w+k-1$ 的一致段必共享种子]))

  rect((9.0, 0.4), (17.2, 3.85), radius: 0.12, fill: white, stroke: 0.75pt + orange)
  content((13.1, 3.5), anchor: "center", small(text(fill: orange)[鸽巢原理零假阴性（Zero FN）]))

  boxnode(draw, (9.4, 2.3), (11.1, 3.05), tiny[段 1 错], bg: red_bg, c: redc)
  boxnode(draw, (11.3, 2.3), (13.0, 3.05), tiny(text(fill: green)[段 2 全对]), bg: green_bg, c: green)
  boxnode(draw, (13.2, 2.3), (14.9, 3.05), tiny[段 3 错], bg: red_bg, c: redc)
  boxnode(draw, (15.1, 2.3), (16.8, 3.05), tiny[段 4 错], bg: red_bg, c: redc)

  content((13.1, 1.55), anchor: "center", tiny[$lt.eq e$ 错切 $e+1$ 段，至少 1 段零错匹配])
  content((13.1, 0.88), anchor: "center", tiny(text(fill: orange)[30x 总填表量相对暴力算法降逾 1400 万倍]))
})
