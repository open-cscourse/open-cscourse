// 交叉耦合或非门构成的 SR 锁存器。两个门都是这一步新加的，所以全部是蓝色。
#import "seqlib.typ": *
#import "@preview/cetz:0.5.3": canvas
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  srlatch((3, 0), accent)
  wire(accent, (0.4, 1.8), (3, 1.8)); lab((0.3, 1.8), [$R$], col: accent, anchor: "east")
  wire(accent, (0.4, -1.8), (3, -1.8)); lab((0.3, -1.8), [$S$], col: accent, anchor: "east")
})
