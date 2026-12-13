// 模板的代价：一份源码，用到几个类型就生成几份机器码。数字由 ../code/tmpl.cpp 实测。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let h = 0.4
  unit(draw, (0, 1.2), (3.5, 1.2 + h), small(mono("template<T> sum_sorted")))
  content((1.75, 1.2 + h + 0.12), anchor: "south", small[一份源码])
  let ts = ("int", "long", "long long", "unsigned", "float", "double")
  for (k, t) in ts.enumerate() {
    let y = 2.3 - k * (h + 0.08)
    unit(draw, (4.1, y), (5.8, y + h), small(mono(t)), new: true)
    line((3.55, 1.2 + h / 2), (4.05, y + h / 2), stroke: 0.6pt + accent, mark: arrow(accent))
  }
  content((4.95, 2.3 + h + 0.12), anchor: "south", small(text(fill: accent)[六份实例化出来的机器码]))

  // 两根柱子：代码段大小
  let bx = 6.9
  let sc = 2.4 / 16324
  rect((bx, 0), (bx + 0.5, 2804 * sc), stroke: 0.8pt + ink, fill: grey)
  content((bx + 0.25, 2804 * sc + 0.08), anchor: "south", small[2804])
  content((bx + 0.25, -0.08), anchor: "north", small[一个实例])
  rect((bx + 1.4, 0), (bx + 1.9, 16324 * sc), stroke: 0.8pt + accent, fill: accent.lighten(88%))
  content((bx + 1.65, 16324 * sc + 0.08), anchor: "south", small(text(fill: accent)[16324]))
  content((bx + 1.65, -0.08), anchor: "north", small[六个实例])
  content((bx + 0.95, 2.75), anchor: "south", small[目标文件代码段的字节数])
})
