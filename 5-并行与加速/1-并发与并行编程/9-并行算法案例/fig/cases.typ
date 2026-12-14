// 本小节的统一问法：四类算法各自的依赖结构。蓝色是可以同时做的那一批，
// 红色是必须一个接一个做的那条链。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let title(x, s) = content((x, 3.55), anchor: "south", small(s))
  // 一、归并排序：分治树，叶子互不依赖，每一级的归并是一条串行的横线
  title(1.6, [排序])
  for (lv, n) in ((0, 1), (1, 2), (2, 4)) {
    for k in range(n) {
      let w = 2.8 / n
      rect((0.2 + k * w, 2.9 - lv * 0.75), (0.2 + (k + 1) * w - 0.08, 3.25 - lv * 0.75),
        radius: 0.05, stroke: 0.6pt + (if lv == 2 { accent } else { warn }),
        fill: if lv == 2 { accent.lighten(88%) } else { warn.lighten(88%) })
    }
  }
  content((1.6, 1.28), anchor: "north", box(width: 3.2cm, tiny[
    叶子上的子问题互不依赖，每向上一级要做一次串行归并，深度 $Theta(n)$]))
  // 二、稀疏矩阵向量乘：各行互不依赖，但行长不等
  title(5.4, [稀疏矩阵])
  let rows = (0.4, 2.4, 0.9, 1.6, 0.3, 1.1)
  for (j, w) in rows.enumerate() {
    rect((4.0, 3.05 - j * 0.3), (4.0 + w, 3.05 - j * 0.3 + 0.22), radius: 0.04,
      stroke: 0.5pt + accent, fill: accent.lighten(88%))
  }
  content((5.4, 1.28), anchor: "north", box(width: 3.2cm, tiny[
    各行互不依赖，深度 $Theta(log n)$；但各行的非零元个数不等，均分行数并不均分工作]))
  // 三、模板计算：轮内并行，轮间依赖
  title(9.2, [模板计算])
  for t in range(3) {
    for k in range(5) {
      rect((7.8 + k * 0.57, 3.0 - t * 0.6), (7.8 + k * 0.57 + 0.45, 3.0 - t * 0.6 + 0.4),
        radius: 0.04, stroke: 0.5pt + accent, fill: accent.lighten(88%))
    }
    if t > 0 {
      line((7.6, 3.0 - t * 0.6 + 0.4), (7.6, 3.0 - t * 0.6 + 0.6), stroke: 0.8pt + warn,
        mark: (start: ">", fill: warn, scale: 0.5))
    }
  }
  content((9.2, 1.28), anchor: "north", box(width: 3.2cm, tiny[
    一轮之内全部格点并行，轮与轮之间全是依赖，深度正比于轮数]))
  // 四、动态规划：反对角线
  title(12.4, [动态规划])
  for i in range(4) {
    for j in range(4) {
      let d = i + j
      rect((11.4 + j * 0.4, 3.1 - i * 0.4), (11.4 + j * 0.4 + 0.32, 3.1 - i * 0.4 + 0.32),
        radius: 0.03, stroke: 0.4pt + (if d == 3 { accent } else { ink }),
        fill: if d == 3 { accent.lighten(80%) } else { grey })
    }
  }
  line((11.4, 1.9), (12.92, 3.42), stroke: (dash: "dashed", paint: accent, thickness: 0.8pt))
  content((12.6, 1.28), anchor: "north", box(width: 3.2cm, tiny[
    同一条反对角线上的格子互不依赖，工作量 $Theta(n m)$ 而深度 $Theta(n + m)$]))
  content((0, 0.05), anchor: "north-west", box(width: 14cm, small[
    四类算法的依赖结构。蓝色是同一时刻可以一起做的那一批，红色是必须一个接一个做的那条链。
    工作量与深度的定义见 5.1.7。]))
})
