// 第 3 步：把热点函数的字节码翻成 x86-64 机器码，写进 mmap 出来的页再跳进去。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let h = 0.4
  unit(draw, (0, 2.2), (2.1, 2.2 + h), small(mono("push local 0")))
  unit(draw, (0, 1.8), (2.1, 2.2), small(mono("push local 1")))
  unit(draw, (0, 1.4), (2.1, 1.8), small(mono("add")))
  unit(draw, (0, 1.0), (2.1, 1.4), small(mono("pop local 0")))
  content((1.05, 2.2 + h + 0.1), anchor: "south", small[15 条字节码的循环体])

  unit(draw, (3.3, 2.2), (6.2, 2.2 + h), small(mono("89 F1 81 C1 … 81 E1 …")), new: true)
  unit(draw, (3.3, 1.8), (6.2, 2.2), small(mono("8B 04 8F 50")), new: true)
  unit(draw, (3.3, 1.4), (6.2, 1.8), small(mono("59 58 01 C8 50")), new: true)
  unit(draw, (3.3, 1.0), (6.2, 1.4), small(mono("58 89 04 8F")), new: true)
  content((4.75, 2.2 + h + 0.1), anchor: "south",
    small(text(fill: accent)[145 字节机器码，写进 #mono("mmap") 的页]))
  line((2.15, 1.75), (3.25, 1.75), stroke: 0.9pt + accent, mark: arrow(accent))

  // 两根时间柱
  let bx = 7.3
  let sc = 1.6
  rect((bx, 1.0), (bx + 0.45, 1.0 + sc), stroke: 0.8pt + ink, fill: grey)
  content((bx + 0.22, 1.0 + sc + 0.08), anchor: "south", small[解释])
  rect((bx + 0.9, 1.0), (bx + 1.35, 1.0 + sc / 7.2), stroke: 0.8pt + accent,
    fill: accent.lighten(88%))
  content((bx + 1.12, 1.0 + sc / 7.2 + 0.08), anchor: "south",
    small(text(fill: accent)[即时编译]))
  content((bx + 0.78, 0.9), anchor: "north", small[同一段代码的耗时之比 7.2])
})
