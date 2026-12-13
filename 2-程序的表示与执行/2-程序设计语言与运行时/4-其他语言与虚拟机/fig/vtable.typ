// C++ 的虚函数：对象里多出的那个指针，以及反汇编里的间接调用。数字由 ../code/vtab.cpp 实测。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let h = 0.4
  // 没有虚函数的对象
  content((0, 2.5), anchor: "west", small[#mono("struct Plain")，#mono("sizeof") 实测 8 字节])
  unit(draw, (0, 1.9), (1.0, 1.9 + h), small(mono("w")))
  unit(draw, (1.0, 1.9), (2.0, 1.9 + h), small(mono("h")))

  // 有虚函数的对象
  content((0, 1.4), anchor: "west", small[#mono("struct Rect : Shape")，#mono("sizeof") 实测 16 字节])
  unit(draw, (0, 0.8), (1.6, 0.8 + h), small(mono("虚表指针")), new: true)
  unit(draw, (1.6, 0.8), (2.6, 0.8 + h), small(mono("w")))
  unit(draw, (2.6, 0.8), (3.6, 0.8 + h), small(mono("h")))
  content((0, 0.6), anchor: "north-west", small(text(fill: accent)[偏移 0，多出 8 个字节]))

  // 虚表
  let tx = 5.0
  content((tx, 1.75 + 0.4 + 0.12), anchor: "west", small[#mono("Rect") 的虚表，全类共用一份])
  unit(draw, (tx, 1.75), (tx + 2.4, 1.75 + h), small(mono("&Rect::area")), new: true)
  unit(draw, (tx, 1.35), (tx + 2.4, 1.75), small(mono("&Rect::~Rect")), new: true)
  line((0.8, 0.8), (0.8, 0.2), (tx + 1.2, 0.2), (tx + 1.2, 1.3), stroke: 0.8pt + accent, mark: arrow(accent))
})
