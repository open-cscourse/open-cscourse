// 第 4 步：标记清除。蓝色是从根出发标到的对象，红色是标不到的垃圾。
// 堆的格式一字未改，清除阶段就是第 1 步那趟按头部大小往后跳的遍历。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左边：把堆看成一张有向图
  unit(draw, (0, 3.5), (2.0, 4.1), tiny[显式注册的根], new: true)
  let node(x, y, name, live) = {
    let c = if live { accent } else { warn }
    circle((x, y), radius: 0.33, stroke: 0.9pt + c, fill: c.lighten(88%))
    content((x, y), tiny(text(fill: c, name)))
  }
  node(0.5, 2.5, [A], true)
  node(1.9, 2.5, [B], true)
  node(1.9, 1.3, [C], true)
  node(3.6, 2.5, [D], false)
  node(3.6, 1.3, [E], false)
  line((0.6, 3.5), (0.5, 2.83), stroke: 0.9pt + accent, mark: arrow(accent))
  line((1.6, 3.5), (1.9, 2.83), stroke: 0.9pt + accent, mark: arrow(accent))
  line((0.83, 2.5), (1.57, 2.5), stroke: 0.8pt + accent, mark: arrow(accent))
  line((1.9, 2.17), (1.9, 1.63), stroke: 0.8pt + accent, mark: arrow(accent))
  line((3.6, 2.17), (3.6, 1.63), stroke: 0.8pt + warn, mark: arrow(warn))
  line((3.37, 1.45), (2.13, 2.35), stroke: 0.8pt + warn, mark: arrow(warn))
  content((2.2, 0.55), anchor: "center",
    tiny[D 还指着 B，但没有任何根到得了 D 和 E，\ 它们就是垃圾])
  // 右边：同一块堆在标记前后与清除之后
  let x0 = 5.6
  let w = 7.0
  let segs = ((0.0, 1.3, [A], true), (1.3, 1.1, [D], false), (2.4, 1.5, [B], true),
              (3.9, 1.2, [E], false), (5.1, 1.9, [C], true))
  let h = 0.62
  // 标记之后
  for (dx, dw, name, live) in segs {
    let c = if live { accent } else { warn }
    rect((x0 + dx, 2.5), (x0 + dx + dw, 2.5 + h), stroke: 0.8pt + c, fill: c.lighten(88%))
    content((x0 + dx + dw / 2, 2.5 + h / 2), tiny(text(fill: c, name)))
  }
  content((x0, 2.5 + h + 0.12), anchor: "south-west", tiny[标记之后：蓝色的块头部置上了标记位])
  // 清除之后，垃圾被释放并与相邻的空闲块合并
  for (dx, dw, name, live) in segs {
    if live {
      rect((x0 + dx, 1.2), (x0 + dx + dw, 1.2 + h), stroke: 0.8pt + ink, fill: grey)
      content((x0 + dx + dw / 2, 1.2 + h / 2), tiny(name))
    } else {
      rect((x0 + dx, 1.2), (x0 + dx + dw, 1.2 + h), stroke: 0.8pt + ink, fill: white)
      content((x0 + dx + dw / 2, 1.2 + h / 2), tiny[空闲])
    }
  }
  content((x0, 1.2 - 0.12), anchor: "north-west",
    tiny[清除之后：没标到的块就地释放，并与相邻的空闲块合并；标记位清零，留给下一轮])
  line((x0 + w + 0.15, 2.5 + h / 2), (x0 + w + 0.15, 1.2 + h / 2),
    stroke: 0.9pt + ink, mark: arrow(ink))
})
