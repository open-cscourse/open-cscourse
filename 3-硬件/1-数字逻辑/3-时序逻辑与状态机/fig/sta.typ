// 最长组合路径决定时钟周期。上图：两个寄存器之间的组合逻辑，最长的一条路径用蓝色标出；
// 下图：一个时钟周期被寄存器的延迟和最长路径用满。
#import "seqlib.typ": *
#import "@preview/cetz:0.5.3": canvas
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  let a = accent
  // 寄存器、组合逻辑、寄存器
  let ff(x, name) = {
    rect((x, -0.8), (x + 2.2, 0.8), stroke: 1.1pt + ink, fill: white)
    lab((x + 1.1, 0.0), name, anchor: "center", size: 7.5pt)
    line((x + 0.8, -0.8), (x + 1.1, -0.5), (x + 1.4, -0.8), stroke: 1.1pt + ink)
  }
  ff(0, [寄存器 1]); ff(11.2, [寄存器 2])
  rect((4.2, -1.8), (8.2, 1.8), stroke: 1.1pt + ink, fill: white)
  lab((6.2, 1.45), [组合逻辑], anchor: "center", size: 7pt)
  // 内部的几条路径：短的是黑色，最长的是蓝色
  awire(ink, (2.2, 0.4), (3.2, 0.4), (3.2, 0.9), (5.0, 0.9), (5.0, 0.4), (7.4, 0.4), (7.4, 0.2), (11.2, 0.2))
  awire(a, (2.2, -0.4), (4.9, -0.4), (4.9, -0.9), (5.4, -0.9), (5.4, -1.2), (7.0, -1.2), (7.0, -0.9), (8.8, -0.9), (8.8, -0.4), (11.2, -0.4))
  lab((6.2, -2.05), [最长路径上的延迟决定周期], col: a, anchor: "north", size: 7pt)
  // 时钟周期条：clk-to-q，最长路径，建立时间
  let u = 0.02
  let tcq = 100; let tcomb = 425; let tsu = 25
  let y = -4.4
  let seg(x0, d, col, name) = {
    rect((x0 * u + 0.4, y), ((x0 + d) * u + 0.4, y + 0.8), fill: col, stroke: 0.6pt + white)
    lab((((x0 + d / 2) * u) + 0.4, y + 0.4), text(fill: white, weight: "bold", name), anchor: "center", size: 6.5pt)
  }
  seg(0, tcq, ink.lighten(40%), [])
  seg(tcq, tcomb, a, [最长路径 425 ps])
  seg(tcq + tcomb, tsu, ink.lighten(40%), [])
  lab((0.4, y - 0.15), [clk 到 q 100 ps], anchor: "north-west", size: 6.5pt, col: ink)
  lab(((tcq + tcomb + tsu) * u + 0.4, y - 0.15), [建立时间 25 ps], anchor: "north-east", size: 6.5pt, col: ink)
  line((0.4, y + 1.2), (0.4, y - 0.1), stroke: (paint: rgb("#C92A2A"), thickness: 0.8pt, dash: "dashed"))
  line(((tcq + tcomb + tsu) * u + 0.4, y + 1.2), ((tcq + tcomb + tsu) * u + 0.4, y - 0.1), stroke: (paint: rgb("#C92A2A"), thickness: 0.8pt, dash: "dashed"))
  lab(((tcq + tcomb + tsu) * u / 2 + 0.4, y + 1.3), [一个时钟周期至少 550 ps], col: rgb("#C92A2A"), anchor: "south", size: 7pt)
})
