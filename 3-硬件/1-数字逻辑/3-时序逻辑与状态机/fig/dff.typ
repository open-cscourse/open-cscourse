// 主从结构的边沿触发 D 触发器。用法：typst compile --root <仓库根> --input v=ms dff.typ dff-ms.svg
// v=ms：结构图，上一步的 D 锁存器（黑色）作为从锁存器，新加的主锁存器和时钟反相器是蓝色；
// v=wave：波形图，数据来自 wave.json，与 code/test.py 中 wave.py 的模拟结果一致。
#import "seqlib.typ": *
#import "@preview/cetz:0.5.3": canvas
#let v = sys.inputs.at("v", default: "ms")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8pt, fill: ink)

#canvas(length: 0.75cm, {
  import draw: *
  if v == "ms" {
    let a = accent
    // 一个 D 锁存器画成方框，左边是 D 和 E，右边是 Q
    let box(x, y, col, title) = {
      rect((x, y - 1.2), (x + 3.2, y + 1.2), stroke: 1.1pt + col, fill: white)
      lab((x + 1.6, y + 0.65), text(weight: "bold", title), col: col, anchor: "center", size: 7.5pt)
      lab((x + 0.15, y - 0.6), [$D$], col: col, size: 7pt)
      lab((x + 3.05, y - 0.6), [$Q$], col: col, anchor: "east", size: 7pt)
    }
    box(2.0, 0, a, [主锁存器])
    box(8.0, 0, ink, [从锁存器])
    // D 进主锁存器，主锁存器的 Q 进从锁存器，从锁存器的 Q 是触发器的输出。
    wire(a, (0.3, -0.6), (2.0, -0.6)); lab((0.2, -0.6), [$D$], col: a, anchor: "east")
    wire(a, (5.2, -0.6), (8.0, -0.6))
    wire(ink, (11.2, -0.6), (12.4, -0.6)); lab((12.5, -0.6), [$Q$], col: ink)
    lab((6.6, -0.5), [主锁存器的 $Q$], col: a, anchor: "south", size: 6.5pt)
    // 主锁存器的 E 来自反相后的时钟，从锁存器的 E 直接来自时钟，两条使能线都画在方框的下沿。
    let ey = -2.6
    wire(a, (3.6, -1.2), (3.6, ey + 0.0)); wire(ink, (9.6, -1.2), (9.6, ey))
    lab((3.75, -1.05), [$E$], col: a, anchor: "west", size: 7pt)
    lab((9.75, -1.05), [$E$], col: ink, anchor: "west", size: 7pt)
    // 时钟总线 clk 在 y = -3.8，从左边进来
    let cy = -3.8
    wire(ink, (0.3, cy), (9.6, cy)); lab((0.2, cy), [时钟 $"clk"$], anchor: "east")
    wire(ink, (9.6, cy), (9.6, ey)); dot((9.6, cy), ink)
    // 时钟在 x 等于 0.9 处分出一路，经反相器接到主锁存器的 E。
    gate("not", (1.2, ey), n: 1, col: a)
    wire(a, (2.5, ey), (3.6, ey))
    wire(ink, (0.9, cy), (0.9, ey), (1.2, ey)); dot((0.9, cy), ink)
  } else {
    let w = json("wave.json")
    let T = 0.34
    let rows = (("d", [数据 $D$], ink), ("clk", [时钟 clk], ink), ("m.q", [主锁存器的输出], accent), ("q", [触发器的输出 $Q$], accent))
    for (r, (key, name, col)) in rows.enumerate() {
      let y = -r * 1.5
      lab((-0.3, y + 0.35), name, col: col, anchor: "east")
      let vals = w.at(key)
      let pts = ((0, vals.at(0) * 0.7 + y),)
      for (t, x) in vals.enumerate().slice(1) {
        if x != vals.at(t - 1) { pts.push((t * T, vals.at(t - 1) * 0.7 + y)) }
        pts.push((t * T, x * 0.7 + y))
      }
      line(..pts, stroke: (if col == accent { 1.6pt } else { 1.1pt }) + col)
    }
    // 上升沿用虚线标出
    for t in (12, 36) {
      line((t * T, 1.0), (t * T, -4.5 - 0.3), stroke: (paint: luma(150), thickness: 0.6pt, dash: "dashed"))
      lab((t * T, 1.05), [上升沿], anchor: "south", size: 6.5pt)
    }
    lab((19 * T, -0.4), [时钟为 1，$D$ 的变化没有影响], col: ink, anchor: "center", size: 6.5pt)
  }
})
