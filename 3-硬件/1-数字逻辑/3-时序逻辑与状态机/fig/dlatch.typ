// D 锁存器：SR 锁存器（黑色）前面加上两个反相器和两个或非门（蓝色），
// 使 R 和 S 不可能同时为 1。e 为 0 时 R 和 S 都是 0，锁存器保持；e 为 1 时 Q 跟随 D。
#import "seqlib.typ": *
#import "@preview/cetz:0.5.3": canvas
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  let a = accent
  srlatch((8, 0), ink)
  // 门控：R 门取 d 和 非e，S 门取 非e 和 非d
  gate("nor", (4, 1.8), col: a)       // 引脚在 2.1 和 1.5
  gate("nor", (4, -1.8), col: a)      // 引脚在 -1.5 和 -2.1
  wire(a, (5.3, 1.8), (8, 1.8)); wire(a, (5.3, -1.8), (8, -1.8))
  // d：直接进 R 门，同时经过反相器进 S 门
  wire(a, (0.3, 2.1), (4, 2.1)); lab((0.2, 2.1), [$D$], col: a, anchor: "east")
  dot((0.7, 2.1), a)
  wire(a, (0.7, 2.1), (0.7, -2.1), (1.2, -2.1))
  gate("not", (1.2, -2.1), n: 1, col: a)
  wire(a, (2.5, -2.1), (4, -2.1))
  // e：经过反相器得到 非e，同时送进 R 门和 S 门
  wire(a, (0.3, -4.2), (1.2, -4.2)); lab((0.2, -4.2), [$E$], col: a, anchor: "east")
  gate("not", (1.2, -4.2), n: 1, col: a)
  wire(a, (2.5, -4.2), (3.3, -4.2), (3.3, 1.5), (4, 1.5))
  dot((3.3, -1.5), a); wire(a, (3.3, -1.5), (4, -1.5))
  lab((3.0, -4.35), [$overline(E)$], col: a, anchor: "north", size: 7pt)
})
