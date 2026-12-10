// 建立时间与保持时间。上图：数据在建立时间之前变化、在保持时间之后才变化，触发器正确采样；
// 下图：数据在窗口之内变化，触发器的输出不确定。
#import "seqlib.typ": *
#import "@preview/cetz:0.5.3": canvas
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  let a = accent
  let ts = 2.2; let th = 1.6       // 建立时间和保持时间的宽度（示意）
  let xe = 6.0                      // 时钟上升沿
  // 画一组波形，y0 是这一组的上沿；bad 为真时，数据在窗口内变化。
  let panel(y0, bad, title) = {
    lab((-0.4, y0 + 0.2), title, anchor: "east", col: if bad { rgb("#C92A2A") } else { a }, size: 7.5pt)
    // 时钟
    lab((-0.4, y0 - 0.45), [时钟], anchor: "east", size: 7pt)
    line((0, y0 - 1.0), (xe, y0 - 1.0), (xe, y0 - 0.1), (xe + 4.5, y0 - 0.1), stroke: 1.1pt + ink)
    // 数据在好的情形里于窗口之前变化，在坏的情形里于窗口之内变化。
    lab((-0.4, y0 - 2.15), [数据 $D$], anchor: "east", size: 7pt)
    let xc = if bad { xe - 0.8 } else { xe - ts - 1.3 }
    line((0, y0 - 2.7), (xc, y0 - 2.7), (xc + 0.3, y0 - 1.8), (xe + 4.5, y0 - 1.8), stroke: 1.1pt + ink)
    // 输出
    lab((-0.4, y0 - 3.85), [输出 $Q$], anchor: "east", size: 7pt)
    if not bad {
      line((0, y0 - 4.4), (xe + 0.9, y0 - 4.4), (xe + 1.2, y0 - 3.5), (xe + 4.5, y0 - 3.5), stroke: 1.6pt + a)
    } else {
      line((0, y0 - 4.4), (xe + 0.9, y0 - 4.4), stroke: 1.6pt + rgb("#C92A2A"))
      // 输出在一段时间内既不是 0 也不是 1，然后随机地落到其中一个
      line((xe + 0.9, y0 - 4.4), (xe + 1.5, y0 - 3.95), (xe + 2.1, y0 - 4.3), (xe + 2.7, y0 - 3.7), (xe + 3.2, y0 - 4.0), stroke: (paint: rgb("#C92A2A"), thickness: 1.6pt, dash: "dotted"))
      line((xe + 3.2, y0 - 4.0), (xe + 3.5, y0 - 3.5), (xe + 4.5, y0 - 3.5), stroke: 1.6pt + rgb("#C92A2A"))
      lab((xe + th + 3.2, y0 - 5.5), [输出不确定，可能振荡一段时间], col: rgb("#C92A2A"), anchor: "east", size: 6.5pt)
    }
    // 窗口
    rect((xe - ts, y0 - 4.9), (xe + th, y0 + 0.4), stroke: (paint: luma(120), thickness: 0.6pt, dash: "dashed"), fill: luma(150).transparentize(88%))
    line((xe, y0 + 0.5), (xe, y0 - 5.0), stroke: (paint: luma(120), thickness: 0.6pt, dash: "dotted"))
  }
  panel(0, false, [数据按时到达])
  panel(-7.2, true, [数据来得太晚])
  // 标出建立时间和保持时间。
  lab((xe - ts / 2, 0.55), [建立时间], anchor: "south", size: 7pt)
  lab((xe + th / 2, 0.55), [保持时间], anchor: "south", size: 7pt)
  lab((xe, -5.2), [上升沿], anchor: "north", size: 7pt)
})
