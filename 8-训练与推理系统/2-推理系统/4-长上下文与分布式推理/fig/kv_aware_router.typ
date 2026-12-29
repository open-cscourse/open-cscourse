#import "@preview/cetz:0.5.3"

#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let muted = rgb("#6C7A89")
#let soft-accent = rgb("#E6F4F6")
#let soft-bad = rgb("#FFF0F0")
#let soft-gray = rgb("#F3F5F7")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  rect((0.0, 2.75), (3.7, 3.72), radius: 3pt, fill: soft-gray, stroke: 0.85pt + ink)
  content((1.85, 3.4), text(size: 7.4pt)[新请求 4000 词元])
  content((1.85, 3.0), text(size: 6.8pt, fill: muted)[含多模态哈希 mm_hash])

  rect((4.35, 1.25), (8.65, 3.82), radius: 4pt, fill: soft-accent, stroke: 1.0pt + accent)
  content((6.5, 3.44), text(size: 7.6pt, fill: accent)[缓存与负载联合路由器])
  content((6.5, 2.86), text(size: 7.0pt, fill: ink)[近似基数树视图])
  content((6.5, 2.3), text(size: 7.0pt, fill: ink)[估计各节点预计 TTFT])
  content((6.5, 1.7), text(size: 6.9pt, fill: accent)[(排队 + 未命中) / 速率])

  line((3.7, 3.24), (4.35, 3.24), mark: (end: ">", size: 0.13), stroke: 0.9pt + ink)

  rect((0.0, 0.35), (3.7, 1.15), radius: 3pt, fill: white, stroke: 0.8pt + muted)
  content((1.85, 0.75), text(size: 6.9pt, fill: muted)[块插入/淘汰事件流同步])
  line((3.7, 0.75), (6.5, 1.25), mark: (end: ">", size: 0.12), stroke: (paint: muted, thickness: 0.8pt, dash: "dashed"))

  let workers = (
    ("节点 0：命中 50%，排队 1600", "预计 90 ms（最优选中）", soft-accent, accent, true),
    ("节点 1：命中 20%，排队 2400", "预计 140 ms", soft-gray, rgb("#CBD5E1"), false),
    ("节点 2：命中 90%，排队 7600", "预计 200 ms（热点排队陷阱）", soft-bad, bad, false),
    ("节点 3：命中 0%，排队 1200", "预计 130 ms（纯最小负载）", soft-gray, rgb("#CBD5E1"), false),
  )

  for i in range(4) {
    let wy = 3.24 - i * 0.98
    let item = workers.at(i)
    rect((9.65, wy), (16.85, wy + 0.84), radius: 3pt, fill: item.at(2), stroke: 0.9pt + item.at(3))
    content((9.95, wy + 0.58), anchor: "west", text(size: 7.1pt, fill: ink)[#item.at(0)])
    content((9.95, wy + 0.22), anchor: "west", text(size: 6.9pt, fill: if i == 2 { bad } else if i == 0 { accent } else { muted })[#item.at(1)])

    if item.at(4) {
      line((8.65, 2.95), (9.65, wy + 0.42), mark: (end: ">", size: 0.14), stroke: 1.25pt + accent)
    } else {
      line((8.65, 2.35), (9.65, wy + 0.42), stroke: (paint: rgb("#CBD5E1"), thickness: 0.7pt, dash: "dashed"))
    }
  }
})
