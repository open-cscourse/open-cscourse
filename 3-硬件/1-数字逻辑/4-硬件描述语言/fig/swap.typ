// swap_nb.v 和 swap_blk.v 在 load 为 0 时描述的电路。图中省略了 load 和它控制的选择器。
// 左边是非阻塞赋值，两根反馈线交叉，两个寄存器互换；右边是阻塞赋值，两个寄存器的输入都接到 b 的输出上。
// 蓝色的是两段代码描述的连线。
#import "lib.typ": *
#import "@preview/cetz:0.5.3": canvas
#show: setup

#canvas(length: 0.75cm, {
  import draw: *
  let a = accent
  // 一个触发器：左下角在 (x, y)，D 端在左边，Q 端在右边，时钟三角形在底边
  let ff(x, y, name) = {
    rect((x, y), (x + 1.4, y + 1.2), radius: 0.08, stroke: 1.1pt + ink, fill: grey)
    line((x + 0.5, y), (x + 0.7, y + 0.25), (x + 0.9, y), stroke: 0.8pt + ink)
    lab((x + 0.7, y + 0.6), mono(name, size: 8pt), anchor: "center")
    lab((x + 0.05, y + 0.6), [D], anchor: "west", size: 5.5pt)
    lab((x + 1.35, y + 0.6), [Q], anchor: "east", size: 5.5pt)
  }
  // 非阻塞赋值
  ff(1.0, 2.0, "a"); ff(1.0, 0.0, "b")
  arr(a, (2.4, 2.6), (3.0, 2.6), (3.0, 1.6), (0.6, 1.6), (0.6, 0.6), (1.0, 0.6))
  arr(a, (2.4, 0.6), (3.4, 0.6), (3.4, -0.4), (0.2, -0.4), (0.2, 2.6), (1.0, 2.6))
  lab((1.8, 3.6), mono([a \<= b;　b \<= a;], size: 7pt), anchor: "south")
  lab((1.8, -0.8), [两个寄存器互换], anchor: "north", size: 7pt)
  // 阻塞赋值
  let dx = 5.6
  ff(dx + 1.0, 2.0, "a"); ff(dx + 1.0, 0.0, "b")
  wire(ink, (dx + 2.4, 2.6), (dx + 3.0, 2.6))
  wire(a, (dx + 2.4, 0.6), (dx + 3.0, 0.6)); dot((dx + 3.0, 0.6), a)
  arr(a, (dx + 3.0, 0.6), (dx + 3.0, -0.4), (dx + 0.6, -0.4), (dx + 0.6, 0.6), (dx + 1.0, 0.6))
  arr(a, (dx + 3.0, 0.6), (dx + 3.0, 1.6), (dx + 0.6, 1.6), (dx + 0.6, 2.6), (dx + 1.0, 2.6))
  lab((dx + 1.8, 3.6), mono([a = b;　b = a;], size: 7pt), anchor: "south")
  lab((dx + 1.8, -0.8), [两个寄存器都装入 b 的旧值], anchor: "north", size: 7pt)
})
