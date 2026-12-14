// 第 5 步：清理的代价随段区占用率上升，数字由 ../code/c5.c 在同样 400 次随机改写下测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let pts = ((0.12, 0.0, 800), (0.25, 5.4, 886), (0.50, 17.4, 1758), (0.69, 29.5, 10086))
  let x0 = 0.0
  let sx = 11.0
  let sy = 0.085
  line((x0, 0), (x0 + sx * 0.80, 0), stroke: 0.8pt + ink, mark: arrow(ink))
  line((x0, 0), (x0, 32 * sy + 0.3), stroke: 0.8pt + ink, mark: arrow(ink))
  content((x0 + sx * 0.80 + 0.12, 0), anchor: "west", tiny[段区占用率])
  content((x0 - 0.1, 32 * sy + 0.3), anchor: "south-west", tiny[清理一段要搬走的活块数（一段 32 块）])
  for (u, m, w) in pts {
    circle((x0 + u * sx, m * sy), radius: 0.07, fill: accent, stroke: none)
    content((x0 + u * sx, m * sy + 0.12), anchor: "south", tiny[#m])
    line((x0 + u * sx, 0), (x0 + u * sx, -0.12), stroke: 0.6pt + ink)
    content((x0 + u * sx, -0.18), anchor: "north", tiny[#calc.round(u * 100)#"%"])
    content((x0 + u * sx, -0.5), anchor: "north", tiny(text(fill: warn)[#w]))
  }
  for i in range(3) {
    let (u1, m1, _) = pts.at(i)
    let (u2, m2, _) = pts.at(i + 1)
    line((x0 + u1 * sx, m1 * sy), (x0 + u2 * sx, m2 * sy), stroke: 0.8pt + accent)
  }
  content((x0 - 0.15, -0.5), anchor: "north-east", tiny(text(fill: warn)[总块写数]))
})
