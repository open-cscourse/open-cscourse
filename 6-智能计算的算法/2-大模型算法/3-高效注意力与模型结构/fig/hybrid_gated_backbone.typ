// 6.2.3 线性状态层与门控全注意力层按 3 比 1 交错混合骨干及离群值抑制门控结构图。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧：3 比 1 交错混合骨干块
  content((3.70, 6.40), anchor: "center", text(fill: blue-s, weight: "bold")[3 比 1 交错混合骨干块])
  let ys = (0.35, 1.75, 3.15, 4.55)
  let labels = (
    [线性状态层 1（零键值缓存）],
    [线性状态层 2（零键值缓存）],
    [线性状态层 3（零键值缓存）],
    [门控全注意力层 4（精确检索）],
  )
  for k in range(4) {
    let yb = ys.at(k)
    let is-full = (k == 3)
    bnode(draw, (0.30, yb), (7.10, yb + 1.02),
      labels.at(k),
      fill: if is-full { green-f } else { blue-f },
      stroke-c: if is-full { green-s } else { blue-s })
    if k < 3 {
      line((3.70, yb + 1.02), (3.70, ys.at(k + 1)), stroke: 0.75pt + slate-s, mark: arr(slate-s))
    }
  }

  // 展开指示虚线
  line((7.10, 5.06), (8.30, 5.06), stroke: (paint: green-s, thickness: 0.8pt, dash: "dashed"), mark: arr(green-s))

  // 右侧：门控全注意力层内部通路
  content((12.95, 6.40), anchor: "center", text(fill: green-s, weight: "bold")[门控全注意力层内部通路])
  bnode(draw, (10.55, 0.35), (15.35, 1.32), [层归一化输入 $X$], fill: slate-f, stroke-c: slate-s)

  bnode(draw, (8.35, 1.95), (12.65, 3.05), [查询键归一化 QK-Norm], fill: blue-f, stroke-c: blue-s)
  bnode(draw, (8.35, 3.55), (12.65, 4.65), [缩放点积全注意力], fill: blue-f, stroke-c: blue-s)
  bnode(draw, (13.25, 2.75), (17.55, 3.95), [输入依赖门控 $sigma(X W_G)$], fill: orange-f, stroke-c: orange-s)

  bnode(draw, (8.65, 5.10), (17.25, 6.02),
    [逐元素门控相乘消除汇聚词元离群尖峰],
    fill: green-f, stroke-c: green-s)

  line((11.60, 1.32), (10.50, 1.95), stroke: 0.75pt + blue-s, mark: arr(blue-s))
  line((10.50, 3.05), (10.50, 3.55), stroke: 0.75pt + blue-s, mark: arr(blue-s))
  line((10.50, 4.65), (11.30, 5.10), stroke: 0.75pt + blue-s, mark: arr(blue-s))

  line((14.30, 1.32), (15.40, 2.75), stroke: 0.75pt + orange-s, mark: arr(orange-s))
  line((15.40, 3.95), (14.60, 5.10), stroke: 0.75pt + orange-s, mark: arr(orange-s))
})
