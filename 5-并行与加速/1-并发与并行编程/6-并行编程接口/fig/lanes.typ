// 手写向量循环的三件事：四条车道各算一条秦九韶链、四个部分和水平相加、
// 尾部不够一个向量宽度的那几个元素落回标量。代码见 ../code/v1.c。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 内存里的数组
  content((-0.15, 4.25), anchor: "east", small[数组])
  for i in range(10) {
    let c = if i < 8 { ink } else { warn }
    rect((i * 0.52, 4.05), (i * 0.52 + 0.48, 4.45), radius: 0.04,
      stroke: 0.6pt + c, fill: if i < 8 { grey } else { warn.lighten(85%) })
  }
  content((2.08, 4.6), anchor: "south", small[一次装载 4 个，地址要在 32 字节的边界上])
  content((4.68, 4.6), anchor: "south", small(text(fill: warn)[尾部]))
  // 一个向量寄存器的四条车道
  for i in range(4) {
    let y = 3.1 - i * 0.66
    line((i * 0.52 + 0.24, 4.05), (0.9, y + 0.21), stroke: 0.5pt + accent, mark: arrow(accent))
    unit(draw, (0.9, y), (2.3, y + 0.42), small[车道 #i], new: true)
    unit(draw, (2.6, y), (4.8, y + 0.42), small[v = v·x + c，15 次], new: true)
    line((2.3, y + 0.21), (2.6, y + 0.21), stroke: 0.7pt + accent, mark: arrow(accent))
    line((4.8, y + 0.21), (5.2, y + 0.21), stroke: 0.7pt + accent, mark: arrow(accent))
    unit(draw, (5.2, y), (6.0, y + 0.42), small[s#i], new: true)
  }
  content((3.7, 3.75), anchor: "south", small[四条车道走同一串指令，互不通气])
  // 水平相加
  line((6.0, 3.31), (6.4, 2.9), stroke: 0.8pt + warn)
  line((6.0, 1.99), (6.4, 2.4), stroke: 0.8pt + warn, mark: arrow(warn))
  line((6.0, 2.65), (6.4, 1.3), stroke: 0.8pt + warn)
  line((6.0, 1.33), (6.4, 0.8), stroke: 0.8pt + warn, mark: arrow(warn))
  unit(draw, (6.4, 2.45), (7.1, 2.8), small[+], new: true, bg: warn.lighten(85%))
  unit(draw, (6.4, 0.6), (7.1, 0.95), small[+], new: true, bg: warn.lighten(85%))
  line((7.1, 2.62), (7.6, 2.0), stroke: 0.8pt + warn)
  line((7.1, 0.77), (7.6, 1.4), stroke: 0.8pt + warn, mark: arrow(warn))
  unit(draw, (7.6, 1.45), (8.4, 1.95), small[s], new: true, bg: warn.lighten(85%))
  content((6.75, 3.0), anchor: "south", small(text(fill: warn)[水平相加]))
  // 尾部
  line((4.9, 4.25), (9.2, 4.25), (9.2, 2.3), stroke: 0.6pt + warn, mark: arrow(warn))
  unit(draw, (8.6, 1.45), (10.4, 1.95), small[尾部逐个标量算], new: true, bg: warn.lighten(85%))
  line((9.5, 2.3), (9.5, 1.95), stroke: 0.6pt + warn, mark: arrow(warn))
  line((8.6, 1.7), (8.4, 1.7), stroke: 0.8pt + warn, mark: arrow(warn))
  content((-0.6, 0.15), anchor: "north-west", note(10.6cm)[向量指令集里没有“把一个寄存器里的元素全加起来”这种操作，所以归约的最后一步要自己拼：把高 128 位取出来与低 128 位相加，再把剩下的两个数水平相加。])
})
