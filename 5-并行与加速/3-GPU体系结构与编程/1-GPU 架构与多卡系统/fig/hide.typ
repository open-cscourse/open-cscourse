// 第 2 步：发射槽的时间线，只画前五百拍。上面只有一个线程束驻留，取数的 200 拍里
// 一条指令也发不出；中间 16 个线程束轮询，大家同时取数又同时等待；下面分成 4 个一组
// 轮转，各组的等待错开。三种情形的周期数由 ../code/g2.c 测得。
#import "common.typ": *
#show: base
#let w = 0.0235
#canvas(length: 1cm, {
  import draw: *
  let span(y, a, b, col, h: 0.26) = {
    rect((a * w, y), (b * w, y + h), stroke: 0.3pt + col.darken(12%), fill: col.lighten(72%))
  }
  let axis(y, n) = {
    line((0, y), (n * w + 0.2, y), stroke: 0.7pt + ink, mark: arrow(ink))
    for c in range(0, n + 1, step: 100) {
      line((c * w, y), (c * w, y - 0.08), stroke: 0.5pt + ink)
      content((c * w, y - 0.14), anchor: "north", tiny[#c])
    }
  }
  // 上：一个线程束
  content((0.0, 4.5), anchor: "north-west", small[1 个槽位：发射效率 0.065，全层 534528 拍])
  span(3.9, 0, 1, accent)
  span(3.9, 200, 261, accent)
  content((231 * w, 4.18), anchor: "south", tiny[15 条乘加加一次回写])
  rect((1 * w, 3.9), (200 * w, 4.16), stroke: (paint: warn, thickness: 0.4pt, dash: "dashed"),
    fill: warn.lighten(92%))
  content((100 * w, 4.03), tiny(text(fill: warn)[一条指令也发不出的 199 拍]))
  axis(3.8, 500)
  // 中：16 个槽位轮询
  content((0.0, 3.3), anchor: "north-west", small[16 个槽位全局轮询：发射效率 0.596，全层 58368 拍])
  for k in range(16) { span(2.7, k, k + 1, accent) }
  rect((16 * w, 2.7), (200 * w, 2.96), stroke: (paint: warn, thickness: 0.4pt, dash: "dashed"),
    fill: warn.lighten(92%))
  content((108 * w, 2.83), tiny(text(fill: warn)[16 个线程束同时取数，于是同时等待]))
  for k in range(16) { span(2.7, 200 + k * 16, 200 + k * 16 + 16, accent) }
  axis(2.6, 500)
  // 下：两级调度
  content((0.0, 2.1), anchor: "north-west", small[16 个槽位分成 4 个一组：发射效率 0.995，全层 35004 拍])
  for g in range(4) {
    for k in range(4) { span(1.5, g * 50 + k, g * 50 + k + 1, gold) }
    for k in range(16) { span(1.5, 200 + g * 50 + k * 4, 200 + g * 50 + k * 4 + 4, gold) }
  }
  content((330 * w, 1.78), anchor: "south", tiny(text(fill: gold.darken(15%))[
    一组停下来等数据时，别的组正好在发射]))
  axis(1.4, 500)
  content((0, 0.95), anchor: "north-west", small[
    模型机取一次数要等 200 拍，而一个线程束从取数到回写只有 17 条指令，
    所以单靠一个线程束，发射槽六十分之一的时间在用。])
})
