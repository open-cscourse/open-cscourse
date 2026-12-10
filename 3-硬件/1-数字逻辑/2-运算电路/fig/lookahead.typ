// 先行进位加法器的结构。用法：typst compile --root <仓库根> --input v=cell lookahead.typ lookahead-cell.svg
// v=cell：四位先行进位加法器。每一位算出生成信号 g 与传播信号 p，先行进位单元（蓝色）一次求出全部进位。
// v=tree：32 位时把四位一组的先行进位单元再分组，组与组之间的先行进位单元（蓝色）同样一次求出进位。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#let v = sys.inputs.at("v", default: "cell")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#let arrow(col, a, b) = draw.line(a, b, stroke: 1.1pt + col, mark: (end: ">", fill: col, scale: 0.5))

#canvas(length: 0.75cm, {
  import draw: *
  let c = accent
  if v == "cell" {
    let xc(i) = 12.0 - 4.2 * i
    // 每一位的切片：上方 a、b 输入和 s 输出，下方 g、p 输出和 c 输入
    for i in range(4) {
      let x = xc(i)
      rect((x - 1.5, 3.4), (x + 1.5, 5.4), stroke: 1.1pt + ink, fill: white)
      lab((x, 4.4), [第 #i 位], col: ink, anchor: "center", size: 7.5pt)
      arrow(ink, (x - 0.9, 7.0), (x - 0.9, 5.4)); lab((x - 0.9, 7.05), [$a_#i$], anchor: "south")
      arrow(ink, (x - 0.1, 7.0), (x - 0.1, 5.4)); lab((x - 0.1, 7.05), [$b_#i$], anchor: "south")
      arrow(ink, (x + 0.9, 5.4), (x + 0.9, 7.0)); lab((x + 0.9, 7.05), [$s_#i$], anchor: "south")
      // 下方：g 在左，p 在中间，进位 c 在右
      arrow(c, (x - 0.9, 3.4), (x - 0.9, 2.0)); lab((x - 0.9, 2.6), [$g_#i$], col: c, anchor: "east", size: 7pt)
      arrow(c, (x - 0.1, 3.4), (x - 0.1, 2.0)); lab((x - 0.1, 2.6), [$p_#i$], col: c, anchor: "east", size: 7pt)
      if i > 0 {
        arrow(c, (x + 0.9, 2.0), (x + 0.9, 3.4)); lab((x + 0.9, 2.6), [$c_#i$], col: c, anchor: "west", size: 7pt)
      }
    }
    rect((-2.0, 0.2), (14.0, 2.0), stroke: 1.1pt + c, fill: white)
    lab((6.0, 1.1), [四位先行进位单元], col: c, anchor: "center", size: 8pt)
    // c_0 从右边进来，同时送给第 0 位和先行进位单元
    wire(c, (15.2, 2.7), (12.9, 2.7)); lab((15.3, 2.7), [$c_0$], col: c)
    arrow(c, (12.9, 2.7), (12.9, 3.4)); dot((12.9, 2.7), c)
    arrow(c, (12.9, 2.7), (12.9, 2.0))
    arrow(c, (-2.0, 1.1), (-2.9, 1.1)); lab((-3.0, 1.1), [$c_4$], col: c, anchor: "east")
  } else {
    // 第 i 个方框（从左数）是第 7 - i 组，即位 4(7 - i) 至 4(7 - i) + 3
    let gx(i) = 1.0 + 2.1 * i
    for i in range(8) {
      rect((gx(i) - 0.8, 0), (gx(i) + 0.8, 1.1), stroke: 1.1pt + ink, fill: white)
      lab((gx(i), 0.55), [第 #(7 - i) 组], col: ink, anchor: "center", size: 7pt)
      // 每组向上送出整组的 G、P（一条线表示），从上面接收进入该组的进位
      arrow(ink, (gx(i) - 0.35, 1.1), (gx(i) - 0.35, 2.6))
      arrow(c, (gx(i) + 0.35, 2.6), (gx(i) + 0.35, 1.1))
      lab((gx(i) - 0.4, 1.85), [$G_#(7 - i)$], col: ink, anchor: "east", size: 6.5pt)
      lab((gx(i) + 0.4, 1.85), [$c_#(28 - 4 * i)$], col: c, anchor: "west", size: 6.5pt)
    }
    for k in range(2) {
      let l = gx(4 * k) - 0.8
      let r = gx(4 * k + 3) + 0.8
      rect((l, 2.6), (r, 3.7), stroke: 1.1pt + c, fill: white)
      lab(((l + r) / 2, 3.15), [组间先行进位单元], col: c, anchor: "center", size: 7.5pt)
      let xm = (gx(4 * k) + gx(4 * k + 3)) / 2
      arrow(ink, (xm - 0.35, 3.7), (xm - 0.35, 5.2)); arrow(c, (xm + 0.35, 5.2), (xm + 0.35, 3.7))
      lab((xm - 0.4, 4.45), [$G'_#(1 - k)$], col: ink, anchor: "east", size: 6.5pt)
      lab((xm + 0.4, 4.45), [$c_#(16 - 16 * k)$], col: c, anchor: "west", size: 6.5pt)
    }
    let l = (gx(1) + gx(2)) / 2 - 0.35 - 0.6
    let r = (gx(5) + gx(6)) / 2 + 0.35 + 0.6
    rect((l, 5.2), (r, 6.3), stroke: 1.1pt + c, fill: white)
    lab(((l + r) / 2, 5.75), [更高一级的先行进位单元], col: c, anchor: "center", size: 7.5pt)
    arrow(c, (r + 0.9, 5.75), (r, 5.75)); lab((r + 1.0, 5.75), [$c_0$], col: c)
    arrow(c, (l, 5.75), (l - 0.9, 5.75)); lab((l - 1.0, 5.75), [$c_(32)$], col: c, anchor: "east")
  }
})
