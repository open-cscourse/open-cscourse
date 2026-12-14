// 第 0 步：映射。左边是它的依赖图，只有一层；右边是本机实测的加速比，数字由 ../code/m0.c 测得。
#import "common.typ": *
#show: base
#let sp = (1.00, 1.99, 1.68, 2.14)
#canvas(length: 1cm, {
  import draw: *
  // 左：依赖图
  let w = 0.62
  cells(draw, 0.3, 2.5, 8, w, 0.45, lab: ([$a_0$], [$a_1$], [$a_2$], [$a_3$], [$a_4$], [$a_5$],
    [$a_6$], [$a_7$]))
  for i in range(8) {
    let x = 0.3 + i * w + w / 2
    line((x, 2.5), (x, 2.05), stroke: 0.7pt + accent, mark: arrow(accent))
    circle((x, 1.85), radius: 0.17, stroke: 0.9pt + accent, fill: accent.lighten(88%))
    content((x, 1.85), tiny[f])
    line((x, 1.68), (x, 1.3), stroke: 0.7pt + accent, mark: arrow(accent))
  }
  cells(draw, 0.3, 0.85, 8, w, 0.45, fills: (accent.lighten(92%),) * 8)
  content((0.3 + 4 * w, 3.15), anchor: "south", small[工作量 $O(n)$，深度 $O(1)$])
  line((5.5, 2.72), (5.5, 1.07), stroke: 0.8pt + warn,
    mark: (start: ">", end: ">", fill: warn, scale: 0.5))
  content((5.6, 1.9), anchor: "west", tiny(text(fill: warn)[只有一层]))
  // 右：加速比
  let bx = 7.6
  let x(i) = bx + 0.85 * i
  let y(v) = 0.85 + v * 0.95
  line((bx - 0.45, y(0)), (x(3) + 0.55, y(0)), stroke: 0.8pt + ink)
  for v in (0, 1, 2) {
    line((bx - 0.52, y(v)), (bx - 0.45, y(v)), stroke: 0.7pt + ink)
    content((bx - 0.58, y(v)), anchor: "east", tiny[#v])
  }
  line((bx - 0.45, y(2.08)), (x(3) + 0.5, y(2.08)), stroke: (dash: "dotted", paint: luma(150)))
  content((x(3) + 0.62, y(2.08)), anchor: "west",
    tiny(text(fill: luma(110))[本机的\ 上限 2.08]))
  for i in range(4) {
    rect((x(i) - 0.26, y(0)), (x(i) + 0.26, y(sp.at(i))), stroke: 0.8pt + accent,
      fill: accent.lighten(if i == 2 { 92% } else { 70% }))
    content((x(i), y(sp.at(i)) + 0.08), anchor: "south", tiny[#sp.at(i)])
    content((x(i), y(0) - 0.1), anchor: "north", tiny[#(i + 1) 条])
  }
  content((x(1.5), y(0) - 0.42), anchor: "north", small[线程数])
  content((0, -0.05), anchor: "north-west", box(width: 14.2cm, small[
    映射的元素之间没有依赖，因此怎么划分都行、不需要任何同步，输出按下标写回原位，
    结果与线程数逐位无关。本机实测两条线程 1.99 倍、四条 2.14 倍，贴着 5.1.1 给出的上限；
    三条线程掉到 1.68，是因为第三条落在 0 号的同胞现场上。]))
})
