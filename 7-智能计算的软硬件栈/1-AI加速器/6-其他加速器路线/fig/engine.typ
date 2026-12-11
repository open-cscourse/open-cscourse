// 四个可卸载的计算引擎共用同一个外壳，差别只在引擎段的数据通路。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 3.3
  let gap = 0.25
  let colx(i) = i * (cw + gap)
  // 共同的外壳
  rect((0, 4.55), (4 * cw + 3 * gap, 5.15), radius: 0.1, fill: luma(235), stroke: 0.9pt + ink)
  content(((4 * cw + 3 * gap) / 2, 4.85),
    small[共同的外壳（通向共享存储的流接口、存储映射的寄存器与作业队列）])
  let names = (
    [卷积引擎], [二值网络引擎], [深度可分离卷积引擎], [浮点矩阵乘阵列],
  )
  for i in range(4) {
    rect((colx(i), 0.3), (colx(i) + cw, 4.3), radius: 0.1, fill: white, stroke: 0.9pt + accent)
    content((colx(i) + cw / 2, 4.15), anchor: "north", strong(text(size: 6.5pt, names.at(i))))
    line((colx(i) + cw / 2, 4.55), (colx(i) + cw / 2, 4.3), stroke: 0.8pt + ink, mark: arrow(ink))
  }
  let box(i, x, y, w, h, body, fill: luma(238)) = {
    rect((colx(i) + x, y), (colx(i) + x + w, y + h), radius: 0.06, fill: fill,
      stroke: 0.6pt + ink)
    content((colx(i) + x + w / 2, y + h / 2), text(size: 5.5pt, align(center, body)))
  }
  let down(i, x, y0, y1) = {
    line((colx(i) + x, y0), (colx(i) + x, y1), stroke: 0.7pt + ink, mark: arrow(ink))
  }
  let ac = accent.lighten(72%)
  // 一、卷积引擎：行缓冲维持一个滑动窗口
  box(0, 0.2, 3.15, 2.9, 0.42, [行缓冲（每拍只读进一个新像素）], fill: ac)
  down(0, 1.7, 3.15, 2.85)
  for r in range(5) {
    for c in range(5) {
      rect((colx(0) + 0.95 + c * 0.3, 1.55 + r * 0.26),
        (colx(0) + 0.95 + c * 0.3 + 0.26, 1.55 + r * 0.26 + 0.22),
        fill: ac, stroke: 0.4pt + accent)
    }
  }
  content((colx(0) + 2.6, 2.2), anchor: "west", text(size: 5.5pt)[5 × 5\ 滑动\ 窗口])
  down(0, 1.7, 1.5, 1.2)
  box(0, 0.5, 0.75, 2.3, 0.42, [加法树与权重寄存器])
  content((colx(0) + 1.7, 0.6), anchor: "north", text(size: 5.5pt)[权重驻留])
  // 二、二值网络引擎：同或加数一的个数
  box(1, 0.15, 3.15, 1.35, 0.42, [输入位向量], fill: ac)
  box(1, 1.8, 3.15, 1.35, 0.42, [权重位向量], fill: ac)
  down(1, 0.825, 3.15, 2.75)
  down(1, 2.475, 3.15, 2.75)
  box(1, 0.5, 2.3, 2.3, 0.42, [同或])
  down(1, 1.65, 2.3, 1.9)
  box(1, 0.5, 1.45, 2.3, 0.42, [数一的个数])
  down(1, 1.65, 1.45, 1.05)
  box(1, 0.5, 0.6, 2.3, 0.42, [累加与阈值])
  // 三、深度可分离卷积引擎：直接吃通道在末维的布局
  for k in range(3) {
    rect((colx(2) + 0.45 + k * 0.18, 3.0 + k * 0.12), (colx(2) + 1.65 + k * 0.18, 3.5 + k * 0.12),
      fill: ac, stroke: 0.5pt + accent)
  }
  content((colx(2) + 2.6, 3.3), text(size: 5.5pt)[通道在\ 末维])
  down(2, 1.2, 2.95, 2.55)
  box(2, 0.25, 2.1, 2.8, 0.42, [逐通道的 3 × 3 乘加])
  down(2, 1.65, 2.1, 1.7)
  box(2, 0.25, 1.25, 2.8, 0.42, [整流与再量化])
  content((colx(2) + 1.65, 1.1), anchor: "north",
    text(size: 5.5pt)[权重驻留，\ 不必先重排数据])
  // 四、浮点矩阵乘阵列：乘加单元沿行级联
  for k in range(4) {
    rect((colx(3) + 0.25 + k * 0.74, 2.7), (colx(3) + 0.25 + k * 0.74 + 0.6, 3.3),
      radius: 0.06, fill: ac, stroke: 0.6pt + accent)
    content((colx(3) + 0.55 + k * 0.74, 3.0), text(size: 5pt)[乘加])
    if k < 3 {
      line((colx(3) + 0.85 + k * 0.74, 3.0), (colx(3) + 0.99 + k * 0.74, 3.0),
        stroke: 0.9pt + accent, mark: arrow(accent))
    }
  }
  for k in range(4) {
    rect((colx(3) + 0.25 + k * 0.74, 1.9), (colx(3) + 0.25 + k * 0.74 + 0.6, 2.5),
      radius: 0.06, fill: ac, stroke: 0.6pt + accent)
    content((colx(3) + 0.55 + k * 0.74, 2.2), text(size: 5pt)[乘加])
    if k < 3 {
      line((colx(3) + 0.85 + k * 0.74, 2.2), (colx(3) + 0.99 + k * 0.74, 2.2),
        stroke: 0.9pt + accent, mark: arrow(accent))
    }
  }
  content((colx(3) + 1.65, 1.75), anchor: "north",
    text(size: 5.5pt)[上一级的结果直接喂给下一级，\ 不回寄存器堆])
})
