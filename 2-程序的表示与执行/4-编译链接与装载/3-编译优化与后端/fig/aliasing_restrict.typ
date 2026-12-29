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

  // Left panel: potential aliasing
  rect((0, 0), (7.6, 6.2), radius: 4pt, stroke: 0.9pt + bad, fill: rgb("#FFFDFD"))
  content((3.8, 5.7), text(weight: "bold", fill: bad)[无 restrict：可能存在指针别名])

  rect((0.5, 4.3), (2.4, 5.0), radius: 3pt, stroke: 0.7pt + ink, fill: white)
  content((1.45, 4.65))[指针 `xp`]
  rect((0.5, 3.2), (2.4, 3.9), radius: 3pt, stroke: 0.7pt + ink, fill: white)
  content((1.45, 3.55))[指针 `yp`]

  rect((4.5, 3.6), (7.1, 4.7), radius: 3pt, stroke: 1.0pt + bad, fill: softbad)
  content((5.8, 4.15))[同一内存单元]

  line((2.4, 4.65), (4.5, 4.3), stroke: 0.9pt + bad, mark: (end: ">"))
  line((2.4, 3.55), (4.5, 4.0), stroke: 0.9pt + bad, mark: (end: ">"))

  rect((0.5, 0.4), (7.1, 2.7), radius: 3pt, stroke: 0.6pt + muted, fill: white)
  content((3.8, 2.25), text(size: 8pt)[第 1 次读 `[yp]`，加 `[xp]` 后写回 `[xp]`])
  content((3.8, 1.55), text(size: 8pt, fill: bad)[被迫第 2 次重读 `[yp]`，再写回 `[xp]`])
  content((3.8, 0.85), text(size: 8pt, fill: muted)[共 3 次内存读、2 次内存写])

  // Right panel: restrict guarantee
  rect((8.4, 0), (16.0, 6.2), radius: 4pt, stroke: 0.9pt + accent, fill: rgb("#FCFFFF"))
  content((12.2, 5.7), text(weight: "bold", fill: accent)[加 restrict：契约保证地址不重叠])

  rect((8.9, 4.3), (10.8, 5.0), radius: 3pt, stroke: 0.7pt + ink, fill: white)
  content((9.85, 4.65))[指针 `xp`]
  rect((8.9, 3.2), (10.8, 3.9), radius: 3pt, stroke: 0.7pt + ink, fill: white)
  content((9.85, 3.55))[指针 `yp`]

  rect((12.7, 4.3), (15.5, 5.0), radius: 3pt, stroke: 0.9pt + accent, fill: soft)
  content((14.1, 4.65))[目标区 `*xp`]
  rect((12.7, 3.2), (15.5, 3.9), radius: 3pt, stroke: 0.9pt + accent, fill: soft)
  content((14.1, 3.55))[源数据 `*yp`]

  line((10.8, 4.65), (12.7, 4.65), stroke: 0.9pt + accent, mark: (end: ">"))
  line((10.8, 3.55), (12.7, 3.55), stroke: 0.9pt + accent, mark: (end: ">"))

  rect((8.9, 0.4), (15.5, 2.7), radius: 3pt, stroke: 0.6pt + muted, fill: white)
  content((12.2, 2.25), text(size: 8pt)[仅读 1 次 `[yp]` 进入寄存器 `eax`])
  content((12.2, 1.55), text(size: 8pt, fill: accent)[寄存器内 `eax + eax` 复用，1 次加回 `[xp]`])
  content((12.2, 0.85), text(size: 8pt, fill: muted)[降至 2 次内存读、1 次内存写])
})
