// 面向 AI 的四类指令集扩展，它们都在往一条指令做更多事、每个数用更少的位这个方向走。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 3.3
  let gap = 0.35
  let col(i, title, lines) = {
    let x = i * (cw + gap)
    rect((x, 1.2), (x + cw, 4.6), radius: 0.1, stroke: 1pt + accent,
      fill: accent.lighten(95%))
    content((x + cw / 2, 4.35), text(size: 7pt, fill: accent, weight: "bold", title))
    for (j, t) in lines.enumerate() {
      content((x + 0.16, 2.22 - j * 0.36), anchor: "west", text(size: 6pt, t))
    }
  }
  // 一、矩阵扩展
  let x = 0 * (cw + gap)
  col(0, [矩阵扩展], ([Intel 的 AMX 用二维瓦片寄存器],
    [Arm 的 SME 带二维累加器阵列], [RISC-V 的矩阵扩展仍在制定]))
  for r in range(3) {
    for c in range(4) {
      rect((x + 0.95 + c * 0.35, 3.05 + r * 0.35), (x + 0.95 + c * 0.35 + 0.3,
        3.05 + r * 0.35 + 0.3), stroke: 0.6pt + accent, fill: accent.lighten(80%))
    }
  }
  content((x + cw / 2, 2.78), text(size: 5.5pt)[一条指令乘一块矩阵])
  // 二、亚字节与混合精度
  let x = 1 * (cw + gap)
  col(1, [亚字节与混合精度],
    ([x86 的 VNNI 把 4 个 8 位乘积], [累加进一个 32 位分道],
     [Arm 的 SDOT、BFDOT 同理]))
  for c in range(4) {
    rect((x + 0.45 + c * 0.42, 3.5), (x + 0.45 + c * 0.42 + 0.38, 3.9),
      stroke: 0.6pt + accent, fill: accent.lighten(80%))
    content((x + 0.45 + c * 0.42 + 0.19, 3.7), text(size: 5pt)[8 位])
  }
  line((x + cw / 2, 3.46), (x + cw / 2, 3.2), stroke: 0.8pt + accent, mark: arrow(accent))
  rect((x + 0.45, 2.78), (x + 2.13, 3.18), stroke: 0.8pt + accent, fill: accent.lighten(88%))
  content((x + 1.29, 2.98), text(size: 5pt)[一个 32 位累加器])
  // 三、装载与运算融合
  let x = 2 * (cw + gap)
  col(2, [装载与运算融合], ([一条指令既取操作数又乘加],
    [省掉的正是如今占三分之二], [指令槽的那些装入指令]))
  rect((x + 0.3, 3.5), (x + 1.5, 3.9), stroke: 0.8pt + ink, fill: grey)
  content((x + 0.9, 3.7), text(size: 5pt)[装入])
  rect((x + 1.8, 3.5), (x + 3.0, 3.9), stroke: 0.8pt + ink, fill: grey)
  content((x + 2.4, 3.7), text(size: 5pt)[乘加])
  line((x + 0.9, 3.46), (x + 1.65, 3.2), stroke: 0.8pt + accent, mark: arrow(accent))
  line((x + 2.4, 3.46), (x + 1.65, 3.2), stroke: 0.8pt + accent, mark: arrow(accent))
  rect((x + 0.75, 2.78), (x + 2.55, 3.18), stroke: 0.8pt + accent, fill: accent.lighten(88%))
  content((x + 1.65, 2.98), text(size: 5pt)[一条指令])
  // 四、微缩放与专用函数
  let x = 3 * (cw + gap)
  col(3, [微缩放与专用函数], ([一组数共用一个指数],
    [每个数只留四位或六位], [另有算指数函数的指令]))
  for c in range(8) {
    rect((x + 0.3 + c * 0.26, 3.5), (x + 0.3 + c * 0.26 + 0.22, 3.9),
      stroke: 0.6pt + accent, fill: accent.lighten(80%))
  }
  rect((x + 2.45, 3.5), (x + 3.05, 3.9), stroke: 0.8pt + accent, fill: accent.lighten(60%))
  content((x + 2.75, 3.7), text(size: 5pt)[指数])
  content((x + 1.2, 3.25), anchor: "north", text(size: 5.5pt)[每个数 4 位])
  content((x + 2.75, 3.25), anchor: "north", text(size: 5.5pt)[整组共用])
  // 底部：共同的方向
  let W = 4 * cw + 3 * gap
  line((0, 0.7), (W, 0.7), stroke: 1.4pt + accent, mark: arrow(accent))
  content((W / 2, 0.4), anchor: "north",
    text(size: 7pt, fill: accent)[一条指令做更多事，每个数用更少的位])
})
