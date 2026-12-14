// 第 0 步：静态划分之后各条线程的时间线。灰色是在算，红色是算完之后空等汇合。
// 数字由 ../code/t0.c 测得，多轮取最快的一轮。
#import "common.typ": *
#show: base
#let u = 0.025
#canvas(length: 1cm, {
  import draw: *
  let x0 = 1.9
  let bar(y, busy, total, lab) = {
    rect((x0, y), (x0 + busy * u, y + 0.38), fill: grey, stroke: 0.4pt + ink)
    if total > busy {
      rect((x0 + busy * u, y), (x0 + total * u, y + 0.38), fill: warn.lighten(80%),
        stroke: (paint: warn, thickness: 0.4pt, dash: "dashed"))
    }
    content((x0 - 0.12, y + 0.19), anchor: "east", tiny(lab))
    content((x0 + busy * u / 2, y + 0.19), tiny[#calc.round(busy) 毫秒])
  }
  // 串行基准
  content((x0 - 0.12, 4.0), anchor: "east", small[一条线程])
  rect((x0, 3.8), (x0 + 362 * u, 4.18), fill: grey, stroke: 0.4pt + ink)
  content((x0 + 181 * u, 3.99), tiny[362 毫秒])
  // 两条线程
  content((x0 - 1.75, 3.1), anchor: "west", small[两条线程，各一半单元])
  bar(2.95, 276, 276, [线程 0])
  bar(2.45, 87, 276, [线程 1])
  content((x0 + 276 * u + 0.12, 2.7), anchor: "west",
    tiny(text(fill: warn)[空等 189 毫秒，加速比只有 1.31]))
  // 四条线程
  content((x0 - 1.75, 1.9), anchor: "west", small[四条线程，各四分之一单元])
  bar(1.55, 248, 249, [线程 0])
  bar(1.15, 93, 249, [线程 1])
  bar(0.75, 115, 249, [线程 2])
  bar(0.35, 46, 249, [线程 3])
  content((x0 + 249 * u + 0.12, 0.95), anchor: "west",
    tiny(text(fill: warn)[四条线程有三条在等，加速比 1.46]))
  line((x0, 0.15), (x0 + 380 * u, 0.15), stroke: 0.8pt + ink, mark: arrow(ink))
  for c in (0, 100, 200, 300) {
    line((x0 + c * u, 0.15), (x0 + c * u, 0.05), stroke: 0.7pt + ink)
    content((x0 + c * u, -0.02), anchor: "north", tiny[#c])
  }
  content((x0 + 380 * u + 0.1, 0.15), anchor: "west", tiny[毫秒])
  content((x0 - 1.85, -0.45), anchor: "north-west", box(width: 11.5cm, small[
    把单元平均分给几条线程，各线程拿到的单元数相同而耗时相差几倍，
    最慢的那条决定全局。四条线程比两条只多拿到 0.15 倍，因为最忙的那条线程并没有变轻。]))
})
