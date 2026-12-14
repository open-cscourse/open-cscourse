// OpenMP 的分叉汇合模型与变量的作用域。哪些共享、哪些私有由规范规定，
// 忘记归约子句的后果由 ../code/v2.c 实测。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 分叉汇合
  unit(draw, (0, 1.5), (1.3, 1.95), small[主线程])
  for i in range(4) {
    let y = 2.55 - i * 0.5
    line((1.3, 1.72), (2.2, y + 0.17), stroke: 0.7pt + accent, mark: arrow(accent))
    unit(draw, (2.2, y), (4.3, y + 0.34), small[线程 #i 算一段迭代], new: true)
    line((4.3, y + 0.17), (5.2, 1.72), stroke: 0.7pt + accent, mark: arrow(accent))
  }
  unit(draw, (5.2, 1.5), (6.5, 1.95), small[主线程])
  content((3.25, 3.05), anchor: "south", small[并行区：进去时分叉，出来时有一道隐含的屏障])
  // 变量作用域
  unit(draw, (0, -0.1), (3.1, 1.0),
    note(2.75cm)[共享：数组 a、全局变量、堆上的对象，各条线程看的是同一份])
  unit(draw, (3.4, -0.1), (6.5, 1.0),
    note(2.75cm)[私有：并行区内声明的变量，以及归约子句给每条线程的那份副本], new: true)
  // 出错的版本
  rect((6.9, -0.1), (10.7, 2.95), radius: 0.08, stroke: 0.9pt + warn, fill: warn.lighten(96%))
  content((7.1, 2.78), anchor: "north-west",
    note(3.4cm)[#text(fill: warn)[忘了写归约子句。] s 在并行区外声明，于是是共享的，两条线程同时对它做读改写，丢掉的更新再也找不回来：准确值是 0.582240，实测跑出 0.3146 和 0.2677，每次还不一样。而中间变量 x、v 按规范同样是共享的，本机编译出来却碰巧是对的，这类错误测不出来。])
})
