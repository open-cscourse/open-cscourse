#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let soft = rgb("#E6F4F6")
#let softbad = rgb("#FCEAEA")
#let muted = rgb("#627484")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  content((8.0, 5.3), text(weight: "bold")[单发射流水线时间轴（访存延迟 3 周期，乘法延迟 2 周期）])

  // Cycle header 0..9
  for c in range(10) {
    let x = 2.6 + c * 1.32
    content((x + 0.62, 4.65), text(size: 7.8pt, fill: muted)[周期 #c])
  }

  // Row 1: In-order (10 cycles, 5 stalls)
  content((1.2, 3.65), text(weight: "bold", fill: bad)[原始顺序\ (10 周期)])
  let row1 = (
    (0, "ldr r1", white, ink),
    (1, "停顿", softbad, bad),
    (2, "停顿", softbad, bad),
    (3, "add r2", white, ink),
    (4, "ldr r3", white, ink),
    (5, "停顿", softbad, bad),
    (6, "停顿", softbad, bad),
    (7, "mul r4", white, ink),
    (8, "停顿", softbad, bad),
    (9, "add r6", white, ink),
  )
  for (c, lbl, fl, st) in row1 {
    let x = 2.6 + c * 1.32
    rect((x, 3.15), (x + 1.24, 4.15), radius: 2.5pt, fill: fl, stroke: 0.8pt + st)
    content((x + 0.62, 3.65), text(size: 7.6pt, fill: st, weight: "bold")[#lbl])
  }

  // Row 2: List scheduled (6 cycles, 1 stall)
  content((1.2, 1.75), text(weight: "bold", fill: accent)[列表调度\ (6 周期)])
  let row2 = (
    (0, "ldr r3", soft, accent),
    (1, "ldr r1", soft, accent),
    (2, "停顿", softbad, bad),
    (3, "mul r4", soft, accent),
    (4, "add r2", soft, accent),
    (5, "add r6", soft, accent),
  )
  for (c, lbl, fl, st) in row2 {
    let x = 2.6 + c * 1.32
    rect((x, 1.25), (x + 1.24, 2.25), radius: 2.5pt, fill: fl, stroke: 0.9pt + st)
    content((x + 0.62, 1.75), text(size: 7.6pt, fill: st, weight: "bold")[#lbl])
  }
  rect((2.6 + 6 * 1.32, 1.25), (2.6 + 9 * 1.32 + 1.24, 2.25), radius: 2.5pt,
       stroke: (paint: accent, thickness: 0.7pt, dash: "dashed"), fill: rgb("#F8FCFD"))
  content((2.6 + 7.9 * 1.32, 1.75), text(size: 8pt, fill: accent)[提前 4 个周期完成])

  content((8.2, 0.45), text(size: 8pt, fill: ink)[按关键路径优先级提前发射独立指令 `ldr r3` 与 `ldr r1`，隐藏访存与乘法等待])
})
