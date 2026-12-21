// 标量处理器在 64x128x128 矩阵乘上的每乘加时钟周期分解（code/bench.c 实测）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 图例置顶，留白充足
  let lg = (
    (0.0, c_comp, [有效乘加（1.0 拍）]),
    (3.3, c_ctrl, [访存指令与循环控制（6.0 拍）]),
    (8.1, c_mem,  [片上 L1 与缺失等待]),
  )
  for (x, col, t) in lg {
    rect((x, 3.65), (x + 0.38, 3.93), fill: col.lighten(30%), stroke: 0.7pt + col)
    content((x + 0.5, 3.79), anchor: "west", tiny(t))
  }

  // 三行水平堆叠条（标量无缓存以折断条示意 207.82 拍，后两行按真实比例 1 cm = 2 拍）
  // 行 1：标量无缓存 207.82 拍（折断表示）
  let y1 = 2.55
  content((-0.2, y1 + 0.28), anchor: "east", small[标量无缓存])
  rect((0.0, y1), (0.5, y1 + 0.56), fill: c_comp.lighten(30%), stroke: 0.6pt + c_comp)
  rect((0.5, y1), (3.5, y1 + 0.56), fill: c_ctrl.lighten(30%), stroke: 0.6pt + c_ctrl)
  rect((3.5, y1), (8.6, y1 + 0.56), fill: c_inter.lighten(55%), stroke: 0.6pt + c_inter)
  // 折断双斜线
  line((5.9, y1 - 0.08), (6.15, y1 + 0.64), stroke: 1.4pt + white)
  line((6.1, y1 - 0.08), (6.35, y1 + 0.64), stroke: 1.4pt + white)
  line((5.9, y1 - 0.08), (6.15, y1 + 0.64), stroke: 0.7pt + ink)
  line((6.1, y1 - 0.08), (6.35, y1 + 0.64), stroke: 0.7pt + ink)
  content((7.4, y1 + 0.28), tiny[等主存 200.8 拍])
  content((8.8, y1 + 0.28), anchor: "west", small[*207.82 拍/乘加*（利用率 0.5%）])

  // 行 2：标量 + 32 KiB L1（命中率 99.86%），15.36 拍（1 MAC + 6.04 ctrl/issue + 8.32 cache）
  let y2 = 1.45
  let s = 0.5
  content((-0.2, y2 + 0.28), anchor: "east", small[标量 + 32 KiB L1])
  rect((0.0, y2), (1.0 * s, y2 + 0.56), fill: c_comp.lighten(30%), stroke: 0.6pt + c_comp)
  rect((1.0 * s, y2), (7.04 * s, y2 + 0.56), fill: c_ctrl.lighten(30%), stroke: 0.6pt + c_ctrl)
  rect((7.04 * s, y2), (15.36 * s, y2 + 0.56), fill: c_mem.lighten(35%), stroke: 0.6pt + c_mem)
  content((11.2 * s, y2 + 0.28), tiny[L1/缺失 8.32 拍])
  content((15.36 * s + 0.2, y2 + 0.28), anchor: "west", small[*15.36 拍/乘加*（利用率 6.5%，命中 99.86%）])

  // 行 3：标量零延迟存储，7.04 拍（1 MAC + 6.04 ctrl/issue）
  let y3 = 0.35
  content((-0.2, y3 + 0.28), anchor: "east", small[标量（零延迟存储）])
  rect((0.0, y3), (1.0 * s, y3 + 0.56), fill: c_comp.lighten(30%), stroke: 0.6pt + c_comp)
  rect((1.0 * s, y3), (7.04 * s, y3 + 0.56), fill: c_ctrl.lighten(30%), stroke: 0.6pt + c_ctrl)
  content((4.0 * s, y3 + 0.28), tiny[控制 6.04 拍])
  content((7.04 * s + 0.2, y3 + 0.28), anchor: "west", small[*7.04 拍/乘加*（利用率 14.2%，85.8% 非计算开销）])

  line((0, 0.05), (9.2, 0.05), stroke: 0.7pt + ink, mark: arrow(ink))
  for v in (0, 4, 8, 12, 16) {
    line((v * s, 0.05), (v * s, -0.07), stroke: 0.6pt + ink)
    content((v * s, -0.2), tiny[#v], anchor: "north")
  }
  content((4.5, -0.6), small[平均每次乘加消耗的时钟周期（第一行折断展示）])
})
