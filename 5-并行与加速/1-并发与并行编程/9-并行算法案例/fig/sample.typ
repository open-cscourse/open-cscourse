// 第 1 步：采样排序的四个阶段。蓝色的三段各条线程独立做，红色的那一小段是串行的，
// 但它只处理 p×B 个计数，与 n 无关。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let strip(x, y, w, h, col, lab) = {
    rect((x, y), (x + w, y + h), radius: 0.05, stroke: 0.7pt + col, fill: col.lighten(88%))
    content((x + w / 2, y + h / 2), tiny(lab))
  }
  // 输入与采样
  strip(0.6, 4.1, 6.6, 0.5, ink, [])
  for k in range(12) {
    let x = 0.9 + k * 0.56
    line((x, 4.1), (x, 4.6), stroke: 1pt + accent)
  }
  content((0.5, 4.35), anchor: "east", small[输入])
  content((7.4, 4.35), anchor: "west", tiny(text(fill: accent)[随机取 $o times B$ 个样本]))
  // 样本排序与取边界
  strip(0.6, 3.2, 3.3, 0.45, accent, [])
  content((0.6, 3.72), anchor: "south-west", tiny[样本排好序])
  for k in range(3) {
    line((1.4 + k * 0.82, 3.2), (1.4 + k * 0.82, 3.65), stroke: 1.1pt + warn)
  }
  content((4.1, 3.42), anchor: "west", tiny[每隔 $o$ 个取一个作边界，得到 $B - 1$ 个边界])
  // 计数与前缀和
  strip(0.6, 2.3, 3.0, 0.45, accent, [各线程数出本段各桶的个数])
  strip(3.9, 2.3, 2.3, 0.45, warn, [对 $p times B$ 个计数做扫描])
  content((6.4, 2.52), anchor: "west", tiny[算出每条线程每个桶的写出位置])
  // 散布与桶内排序
  strip(0.6, 1.4, 3.0, 0.45, accent, [按位置散布])
  for (k, w) in ((0, 1.3), (1, 1.1), (2, 1.5), (3, 1.2)) {
    let x = 4.1 + k * 1.6
    strip(x, 1.4, w, 0.45, accent, tiny[桶 #k])
  }
  content((0.5, 1.62), anchor: "east", small[])
  content((10.4, 1.62), anchor: "west", tiny[各桶独立排序，排完首尾相接就是结果])
  for (y0, y1) in ((4.05, 3.7), (3.15, 2.8), (2.25, 1.9)) {
    line((0.9, y0), (0.9, y1), stroke: 0.8pt + ink, mark: arrow(ink))
  }
  content((0, 1.0), anchor: "north-west", box(width: 14cm, small[
    四个阶段里只有扫描那一段是串行的，而它处理的是 $p times B$ 个计数，与 $n$ 无关。
    关键路径因此是“扫一遍数组、再排完最大的一个桶”，桶越多这条路径越短。
    映射、扫描与散布三样原语的定义见 5.1.8。]))
})
