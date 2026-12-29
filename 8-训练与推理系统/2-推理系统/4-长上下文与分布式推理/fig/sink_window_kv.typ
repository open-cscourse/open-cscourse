#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#6C7A89")
#let soft-accent = rgb("#E6F4F6")
#let soft-bad = rgb("#FFF0F0")
#let soft-gray = rgb("#F1F4F7")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  let draw-row(y, title, tag, tag-col, mode) = {
    content((0.0, y + 0.25), anchor: "west", text(size: 7.8pt, fill: ink)[#title])
    content((16.1, y + 0.68), anchor: "east", text(size: 6.9pt, fill: tag-col)[#tag])

    for i in range(12) {
      let x0 = 4.15 + i * 1.0
      let x1 = x0 + 0.86
      let fill-c = soft-gray
      let stroke-c = muted
      let lbl = str(i)

      if mode == "full" {
        fill-c = soft-accent
        stroke-c = accent
      } else if mode == "window" {
        if i < 2 {
          fill-c = soft-bad
          stroke-c = bad
        } else if i >= 7 {
          fill-c = soft-accent
          stroke-c = accent
        } else {
          stroke-c = rgb("#C5CED6")
        }
      } else if mode == "sink" {
        if i < 2 {
          fill-c = rgb("#B8E2E8")
          stroke-c = accent
          lbl = "S" + str(i)
        } else if i == 4 {
          fill-c = soft-accent
          stroke-c = accent
          lbl = "H"
        } else if i >= 8 {
          fill-c = soft-accent
          stroke-c = accent
          lbl = "W" + str(i - 8)
        } else {
          stroke-c = rgb("#C5CED6")
        }
      }

      rect((x0, y), (x1, y + 0.5), radius: 2pt, fill: fill-c, stroke: 0.8pt + stroke-c)
      content(((x0 + x1) / 2, y + 0.25), text(size: 6.8pt, fill: ink)[#lbl])
    }
  }

  draw-row(2.9, "全量键值缓存", "128K 占 16 GiB，1M 达 128 GiB 溢出", bad, "full")
  draw-row(1.72, "纯滑动窗口", "首段锚点被淘汰，困惑度升至 5158", bad, "window")
  draw-row(0.55, "汇聚点 + 滑窗 / H2O", "常驻首段锚点与重击词元，困惑度 5.40", accent, "sink")

  line((4.25, 1.8), (4.9, 2.15), stroke: 0.95pt + bad)
  line((5.25, 1.8), (5.9, 2.15), stroke: 0.95pt + bad)

  line((4.15, 0.38), (6.0, 0.38), stroke: 0.95pt + accent)
  content((5.08, 0.12), text(size: 6.8pt, fill: accent)[汇聚锚点 (Sink)])

  line((8.15, 0.38), (9.0, 0.38), stroke: 0.95pt + accent)
  content((8.58, 0.12), text(size: 6.8pt, fill: accent)[H2O 重击点])

  line((12.15, 0.38), (16.01, 0.38), stroke: 0.95pt + accent)
  content((14.08, 0.12), text(size: 6.8pt, fill: accent)[局部窗口（缓存内相对位置重编码）])
})
