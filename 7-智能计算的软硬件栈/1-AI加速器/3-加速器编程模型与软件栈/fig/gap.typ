// 同一件事的两种做法。上面是本节这台机器：一个核一条指令流，搬运与计算怎么错开由程序在
// 编译期排好，排不准就留下气泡。下面是图形处理器：几个线程束交错执行，哪一个阻塞就换下一个，
// 气泡由硬件在运行时填上。示意图不按真实比例。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bar(y, a, b, col, label) = {
    rect((a, y), (b, y + 0.38), fill: col, stroke: 0.3pt + ink)
    if label != none { content(((a + b) / 2, y + 0.19), text(size: 5.5pt, label)) }
  }
  let icol = accent.lighten(60%)
  let ccol = accent.lighten(85%)
  // 上：静态编排
  content((0.1, 4.5), anchor: "west", small[程序自己排流水：能用的只有编译期知道的信息])
  content((2.5, 4.0), anchor: "east", text(size: 6pt)[搬运流])
  content((2.5, 3.5), anchor: "east", text(size: 6pt)[计算流])
  for (a, b) in ((2.6, 4.2), (5.4, 7.0), (8.2, 9.8)) { bar(3.95, a, b, icol, [搬运下一块]) }
  for (a, b) in ((4.3, 5.3), (7.1, 8.1), (9.9, 10.9)) { bar(3.45, a, b, ccol, [计算这一块]) }
  for (a, b) in ((5.3, 6.3), (8.1, 9.1)) {
    rect((a, 3.45), (b, 3.83), fill: warn.lighten(80%),
      stroke: (paint: warn, dash: "dashed", thickness: 0.5pt))
    content(((a + b) / 2, 3.64), text(size: 5.5pt, fill: warn)[气泡])
  }
  // 下：动态掩盖
  content((0.1, 2.75), anchor: "west", small[硬件交错几个线程束：用的是运行时才知道的信息])
  for w in range(4) {
    let y = 2.2 - w * 0.46
    content((2.5, y + 0.19), anchor: "east", text(size: 6pt)[线程束 #w])
    for k in range(3) {
      let a = 2.6 + k * 2.6 + w * 0.65
      bar(y, a, a + 0.65, ccol, none)
      bar(y, a + 0.65, a + 1.95, icol, none)
    }
  }
  content((2.5, 0.19), anchor: "east", text(size: 6pt)[运算单元])
  bar(0.0, 2.6, 10.9, ccol, [四个线程束轮流占住运算单元，一个在等数据就换下一个，中间没有空拍])
  content((0.1, -0.5), anchor: "west", text(size: 6.5pt)[
    代价是前端要多出一套线程束调度，换来的是初学者随手写出来的程序也能跑出不错的性能])
  // 图例
  rect((7.3, 2.64), (7.65, 2.86), fill: ccol, stroke: 0.3pt + ink)
  content((7.75, 2.75), anchor: "west", text(size: 5.5pt)[在运算单元上])
  rect((9.3, 2.64), (9.65, 2.86), fill: icol, stroke: 0.3pt + ink)
  content((9.75, 2.75), anchor: "west", text(size: 5.5pt)[在等数据])
})
