// 二到四译码器的门级电路：每根输出线由一个或非门产生。图中的电路全部是新加的，所以是蓝色。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  let names = ($s_1$, $s_0$)
  // 输出 i 为 1，当且仅当每一位都与 i 相符。第 i 个或非门取的是“不符时会为 1”的那些线：
  // i 的这一位是 0 时取 s 本身，是 1 时取 s 的反相。
  let terms = range(4).map(i => ((0, calc.quo(i, 2) == 1), (1, calc.rem(i, 2) == 1)))
  plane(names, terms, "nor", row0: -2.8)
  let gx = plane-gx(2)
  for i in range(4) {
    let o = gout((gx, -2.8 - i * 1.4), "nor")
    wire(accent, o, (o.at(0) + 0.8, o.at(1))); lab((o.at(0) + 0.9, o.at(1)), [$y_#i$], col: accent)
  }
  lab((0.0, -8.6), [$y_i$ 为 1，当且仅当 $s_1 s_0$ 表示的数等于 $i$], col: ink, anchor: "west", size: 7pt)
})
