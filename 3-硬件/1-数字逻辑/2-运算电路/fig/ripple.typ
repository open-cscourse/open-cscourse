// 四位行波进位加法器：四个全加器首尾相接，进位从最低位逐位传到最高位。
// 全加器用黑色，新加的是把它们连起来的进位线，用蓝色。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  let xc(i) = 13.0 - 4.0 * i
  for i in range(4) {
    let x = xc(i)
    rect((x - 1.3, -0.9), (x + 1.3, 0.9), stroke: 1.1pt + ink, fill: white)
    lab((x, 0), [全加器], col: ink, anchor: "center", size: 7.5pt)
    wire(ink, (x - 0.6, 2.2), (x - 0.6, 0.9)); lab((x - 0.6, 2.25), [$a_#i$], anchor: "south")
    wire(ink, (x + 0.6, 2.2), (x + 0.6, 0.9)); lab((x + 0.6, 2.25), [$b_#i$], anchor: "south")
    wire(ink, (x, -0.9), (x, -2.1)); lab((x, -2.15), [$s_#i$], anchor: "north")
    // 进位线：第 i 个全加器的进位输出接到第 i+1 个的进位输入
    if i < 3 {
      line((x - 1.3, 0), (xc(i + 1) + 1.3, 0), stroke: 1.1pt + accent, mark: (end: ">", fill: accent, scale: 0.5))
      lab((x - 2.0, 0.1), [$c_#(i + 1)$], col: accent, anchor: "south")
    }
  }
  line((xc(0) + 2.4, 0), (xc(0) + 1.3, 0), stroke: 1.1pt + accent, mark: (end: ">", fill: accent, scale: 0.5)); lab((xc(0) + 2.5, 0), [$c_0$], col: accent)
  line((xc(3) - 1.3, 0), (xc(3) - 2.4, 0), stroke: 1.1pt + accent, mark: (end: ">", fill: accent, scale: 0.5)); lab((xc(3) - 2.5, 0), [$c_4$], col: accent, anchor: "east")
})
