// Go 的接口值：gc 实现里的两个字。数字由 ../code/iface.go 实测。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let h = 0.42
  unit(draw, (0.9, 1.6), (3.3, 1.6 + h), small(mono("类型与方法表")), new: true)
  unit(draw, (0.9, 1.1), (3.3, 1.1 + h), small(mono("数据")), new: true)
  content((2.1, 1.6 + h + 0.15), anchor: "south",
    small[一个接口值，#mono("unsafe.Sizeof") 实测 16 字节])
  content((0.8, 1.6 + h / 2), anchor: "east", small[第 0 个字])
  content((0.8, 1.1 + h / 2), anchor: "east", small[第 1 个字])

  unit(draw, (4.4, 1.6), (7.3, 1.6 + h), small(mono("(*Rect, Area) 的表")))
  unit(draw, (4.4, 1.1), (7.3, 1.1 + h), small(mono("堆上的 Rect{3,4}")))
  line((3.35, 1.6 + h / 2), (4.35, 1.6 + h / 2), stroke: 0.8pt + accent, mark: arrow(accent))
  line((3.35, 1.1 + h / 2), (4.35, 1.1 + h / 2), stroke: 0.8pt + accent, mark: arrow(accent))
})
