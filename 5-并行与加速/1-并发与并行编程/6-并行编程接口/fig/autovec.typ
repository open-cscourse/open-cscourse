// 同一个循环在四组编译选项下被编译成什么。各行的时间由 ../code/v0.c 测得，
// 指令的构成由 gcc -S 的输出读出。红色是按源码次序逐个加回去的那几条标量加法。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let lane(x, y, n, c) = {
    for i in range(n) {
      rect((x + i * 0.34, y), (x + i * 0.34 + 0.3, y + 0.3), radius: 0.04,
        stroke: 0.6pt + c, fill: c.lighten(80%))
    }
  }
  let rows = (
    ("-O2", 1, 0, [15 次乘、15 次加，一次一个数], [24.03], false),
    ("-O3", 2, 2, [两条车道，车道的和按次序逐个加回 s], [6.59], true),
    ("-O3 -march=native", 4, 4, [四条车道，乘加合成一条 FMA 指令], [4.02], true),
    ("再加 -ffast-math", 4, 0, [允许重排加法，部分和留在向量寄存器里], [1.35], true),
  )
  for (i, r) in rows.enumerate() {
    let y = 3.3 - i * 1.0
    content((-0.1, y + 0.15), anchor: "east", mono(r.at(0)))
    lane(0.1, y, r.at(1), if r.at(5) { accent } else { ink })
    content((1.65, y + 0.15), anchor: "west", small(r.at(3)))
    if r.at(2) > 0 {
      for k in range(r.at(2)) {
        line((6.6 + k * 0.18, y), (6.6 + k * 0.18, y + 0.3), stroke: 1.2pt + warn)
      }
      content((7.4, y + 0.15), anchor: "west", small(text(fill: warn)[#r.at(2) 条标量加法]))
    }
    content((11.1, y + 0.15), anchor: "east", small[#r.at(4) 纳秒])
  }
  content((11.1, 3.85), anchor: "east", small[每个样本])
  content((-1.5, -0.5), anchor: "north-west", note(11.4cm)[归约那一笔是关键：不许重排加法次序时，编译器只能把车道里的部分和按源码的次序一条一条加回去，于是每轮迭代都要走一串相互依赖的标量加法；允许重排之后部分和就能留在向量寄存器里，到循环结束才合并一次。])
})
