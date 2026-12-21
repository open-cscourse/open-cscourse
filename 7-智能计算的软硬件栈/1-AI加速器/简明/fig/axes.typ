// 专用化的四个维度。每一行是一个维度，从左到右专用化程度由浅到深，位置只表示相对关系。
// stage 0 只画这台深度学习处理器的位置，stage 1 再加上三类主流商用芯片。
#import "common.typ": *
#show: base
#let stage = int(sys.inputs.at("stage", default: "0"))
#canvas(length: 1cm, {
  import draw: *
  let w = 9.6
  let names = ([数据位宽], [并行粒度], [片上存储], [控制])
  let marks = (
    ((0.05, [FP32]), (0.3, [BF16]), (0.58, [FP8]), (0.85, [INT8])),
    ((0.05, [标量]), (0.26, [向量]), (0.55, [16×16 矩阵]), (0.88, [256×256 矩阵])),
    ((0.05, [硬件缓存]), (0.33, [几十 KiB 便笺]), (0.62, [四级显式缓冲]),
      (0.90, [24 MiB 统一缓冲])),
    ((0.05, [乱序执行]), (0.35, [多队列并行]), (0.66, [软件事件同步]), (0.91, [粗粒度静态时序])),
  )
  for (i, name) in names.enumerate() {
    let y = 3.0 - i * 0.85
    content((-0.15, y), anchor: "east", small(name))
    line((0, y), (w, y), stroke: 0.9pt + ink, mark: arrow(ink))
    for (p, lab) in marks.at(i) {
      line((p * w, y - 0.08), (p * w, y + 0.08), stroke: 0.8pt + accent)
    }
  }
  content((w / 2, 3.65), anchor: "south", small[专用化程度由浅到深])
  let chips = if stage == 0 {
    (([这台深度学习处理器], (0.05, 0.55, 0.33, 0.66), accent, none),)
  } else {
    (
      ([这台深度学习处理器], (0.05, 0.55, 0.33, 0.66), luma(150), none),
      ([Google TPU v1], (0.85, 0.88, 0.90, 0.91), accent, none),
      ([华为昇腾达芬奇架构], (0.3, 0.55, 0.62, 0.66), warn, "dashed"),
      ([端侧加速器], (0.85, 0.55, 0.33, 0.66), luma(90), "dotted"),
    )
  }
  for (k, (name, ps, col, dash)) in chips.enumerate() {
    let pts = ()
    for (i, p) in ps.enumerate() { pts.push((p * w, 3.0 - i * 0.85)) }
    line(..pts, stroke: (paint: col, thickness: 1.1pt, dash: dash))
    let lx = 0.2 + calc.rem(k, 2) * 4.9
    let ly = -0.5 - calc.floor(k / 2) * 0.42
    line((lx, ly), (lx + 0.7, ly), stroke: (paint: col, thickness: 1.1pt, dash: dash))
    content((lx + 0.8, ly), anchor: "west", text(size: 6pt, name))
  }
  for (i, name) in names.enumerate() {
    let y = 3.0 - i * 0.85
    for (p, lab) in marks.at(i) {
      content((p * w, y + 0.12), anchor: "south",
        box(fill: white, inset: (x: 1.5pt, y: 0.5pt), text(size: 6pt, fill: accent, lab)))
    }
  }
})
