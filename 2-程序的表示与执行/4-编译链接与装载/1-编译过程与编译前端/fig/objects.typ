// 第 5 步之后还差的两样：对象与方法在机器级的样子（左），一次编译还缺的三块（右）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(accent)
  // 左：对象与方法
  content((0, 4.3), anchor: "north-west", small[*对象与方法*])
  unit(draw, (0, 2.5), (2.6, 3.8), small[对象\ \ 字段 0\ 字段 1], new: true)
  unit(draw, (3.6, 3.1), (7.2, 3.8), small[`p.dist(q)`])
  unit(draw, (3.6, 2.1), (7.2, 2.8), small[`dist(p, q)`], new: true)
  line((5.4, 3.1), (5.4, 2.8), stroke: 1pt + accent, mark: ar)
  content((7.4, 2.45), anchor: "west", tiny[目标对象当作\ 第一个实参])
  line((3.6, 2.45), (2.6, 2.45), stroke: 1pt + accent, mark: ar)
  content((0, 1.95), anchor: "north-west", tiny[
    构造函数编成一次内存分配调用；字段访问编成相对对象指针的偏移；\
    方法可以被覆盖时，对象里再多存一个指向函数指针表的字段。])
  // 右：还差什么
  content((0, 1.05), anchor: "north-west", small[*这个编译器还差的三块*])
  let box(x, t, n) = {
    unit(draw, (x, -0.3), (x + 3.0, 0.45), small(t))
    content((x + 1.5, -0.35), anchor: "north", tiny(text(fill: accent, n)))
  }
  box(0.0, [中间表示与优化], [2.4.2 与 2.4.3])
  box(3.4, [指令选择与寄存器分配], [2.4.3])
  box(6.8, [汇编、链接与装载], [2.4.4])
})
