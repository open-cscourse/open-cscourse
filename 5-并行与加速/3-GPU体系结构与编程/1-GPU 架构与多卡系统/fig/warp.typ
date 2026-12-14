// 第 1 步：同一个计算按 1、8、32 条通道分组，指令数差 32 倍。
// 每行画出一条指令覆盖的通道，指令条数由 ../code/g1.c 测得。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cell = 0.22
  let rows = ((0, 1, [标量：一条指令一个元素], 1114112),
    (1, 8, [向量：一条指令 8 条车道，就是本机的 AVX2], 139264),
    (2, 32, [线程束：一条指令 32 条通道], 34816))
  for (r, w, name, insts) in rows {
    let y = 2.6 - r * 1.3
    content((0.0, y + 0.95), anchor: "north-west", small(name))
    unit(draw, (0.0, y + 0.42), (1.4, y + 0.78), tiny[取指译码], new: r == 2)
    for l in range(w) {
      rect((0.0 + l * cell, y), (0.0 + l * cell + cell - 0.035, y + 0.34),
        stroke: 0.45pt + if r == 2 { accent.darken(10%) } else { luma(120) },
        fill: if r == 2 { accent.lighten(80%) } else { luma(228) })
    }
    line((0.7, y + 0.42), (0.7, y + 0.36), stroke: 0.5pt + ink, mark: arrow(ink))
    content((32 * cell + 0.25, y + 0.17), anchor: "west", small[#insts 条指令])
  }
  content((0.0, -0.35), anchor: "north-west", small[
    三行算的是同一个计算，32 条通道上一共做 1114112 次乘加。一条指令管的通道数翻多少倍，
    指令数就少多少倍；\ 差别只在谁把通道凑成一组：向量机由程序在源码里写死，
    线程束由硬件在运行时凑。])
})
