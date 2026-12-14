// 向量宽度与线程数是两条正交的轴，同一个循环在四个角上的实测时间由 ../code/v3.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cell(cx, cy, t, s, new) = {
    unit(draw, (cx, cy), (cx + 2.8, cy + 1.15), align(center, small[#t\ #s]), new: new)
  }
  // 两条轴
  line((-0.2, -0.2), (-0.2, 3.3), stroke: 0.9pt + ink, mark: arrow(ink))
  line((-0.2, -0.2), (7.5, -0.2), stroke: 0.9pt + ink, mark: arrow(ink))
  content((-0.25, 3.35), anchor: "south-west", small[线程数])
  content((3.65, -0.42), anchor: "north", small[一条指令处理几个数])
  // 四个角
  cell(0.2, 0.2, [一条线程、一个数], [0.0993 秒], false)
  cell(4.5, 0.2, [一条线程、四个数], [0.0084 秒], true)
  cell(0.2, 2.0, [四条线程、一个数], [0.0493 秒], false)
  cell(4.5, 2.0, [四条线程、四个数], [0.0036 秒], true)
  // 倍数
  content((3.75, 0.78), anchor: "center", small(text(fill: accent)[11.8 倍]))
  content((3.75, 2.58), anchor: "center", small(text(fill: accent)[13.8 倍]))
  content((1.6, 1.6), anchor: "center", small[2.0 倍])
  content((5.9, 1.6), anchor: "center", small[2.4 倍])
  content((-0.3, -0.75), anchor: "north-west", note(7.7cm)[两条轴互不替代：沿横轴走是数据级并行，一条指令同时作用在四个双精度数上；沿纵轴走是任务级并行，几条执行流各算一段。两步都走下来是 27.9 倍。])
})
