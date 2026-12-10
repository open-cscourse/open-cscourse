// 最简单的反馈：一个反相器的输出接回自己的输入。蓝色标出这一步新加的那根连线。
#import "seqlib.typ": *
#import "@preview/cetz:0.5.3": canvas
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  gate("not", (2, 0), n: 1)
  wire(ink, (3.3, 0), (4.4, 0)); lab((4.5, 0), [$x$])
  dot((3.9, 0), accent)
  wire(accent, (3.9, 0), (3.9, 1.6), (0.8, 1.6), (0.8, 0), (2, 0))
  lab((2.35, 1.75), [反馈线], col: accent, anchor: "south")
})
