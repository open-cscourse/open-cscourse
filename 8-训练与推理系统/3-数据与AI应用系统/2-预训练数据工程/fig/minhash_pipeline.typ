// 8.3.2 MinHash 签名条带化分桶与并查集连通分量裁剪
#import "common.typ": *
#show: fig-page

#canvas(length: 0.78cm, {
  import draw: *

  // 顶层：两篇近似改写文档的 n-gram 集合
  rbox(draw, (0.4, 6.6), (8.1, 7.9), [原网页 $A$ 的 $n$-gram 词块集\ $S(A) = \{g_1, g_2, g_4, g_5\}$], fill: blue-f, stroke-col: blue-s)
  rbox(draw, (9.1, 6.6), (16.8, 7.9), [改写页 $B$ 的 $n$-gram 词块集\ $S(B) = \{g_1, g_2, g_4, g_6\}$], fill: blue-f, stroke-col: blue-s)

  line((4.25, 6.6), (4.25, 5.95), stroke: 0.9pt + blue-s, mark: arr(blue-s))
  line((12.95, 6.6), (12.95, 5.95), stroke: 0.9pt + blue-s, mark: arr(blue-s))

  // 第二层：提取 K = b * r 维最小哈希签名并切分条带
  rbox(draw, (0.4, 3.85), (8.1, 5.95), [签名 $M(A)$（$b$ 个条带，每带 $r$ 行）\ 首条带 `[12, 07, 45]` 完全一致\ 次条带 `[31, 88, 19]` 局部相异], fill: gray-f, stroke-col: blue-s)
  rbox(draw, (9.1, 3.85), (16.8, 5.95), [签名 $M(B)$（单维相等概率等于 $s$）\ 首条带 `[12, 07, 45]` 完全一致\ 次条带 `[31, 04, 19]` 局部相异], fill: gray-f, stroke-col: blue-s)

  line((4.25, 3.85), (7.2, 3.1), stroke: 0.9pt + orange-s, mark: arr(orange-s))
  line((12.95, 3.85), (10.0, 3.1), stroke: 0.9pt + orange-s, mark: arr(orange-s))

  // 第三层：条带哈希桶碰撞
  rbox(draw, (1.5, 1.8), (15.7, 3.1), [任一条带 $r$ 行全同即散列至同一 LSH 哈希桶\ 复合桶键 `(band=1, 12, 07, 45)` 碰撞产出候选对 $(A, B)$], fill: orange-f, stroke-col: orange-s)

  line((8.6, 1.8), (8.6, 1.25), stroke: 0.9pt + green-s, mark: arr(green-s))

  // 第四层：并查集连通分量裁剪
  rbox(draw, (1.5, 0.0), (15.7, 1.25), [路径压缩并查集合并传递相似簇 $(A, B), (B, C)$，每簇仅留首篇代表元 $A$], fill: green-f, stroke-col: green-s)
})
