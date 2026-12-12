// 标量浮点的两套寄存器：x87 的八个 80 位寄存器排成一个栈，SSE 的 xmm 可以随便点名。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左边：x87 的寄存器栈
  content((0, 5.9), anchor: "west", small[x87 的八个 80 位寄存器排成一个栈])
  for i in range(0, 8) {
    let y = 1.5 + i * 0.5
    let top = i == 4
    rect((1.5, y), (4.3, y + 0.45), radius: 0.06,
      stroke: 0.8pt + (if top { accent } else { ink }),
      fill: if top { accent.lighten(88%) } else { grey })
    content((1.65, y + 0.225), anchor: "west", mono("R" + str(i)))
    if i >= 4 {
      content((4.15, y + 0.225), anchor: "east", mono("ST(" + str(i - 4) + ")"))
    }
  }
  line((1.1, 3.72), (1.45, 3.72), mark: arrow(accent), stroke: 1pt + accent)
  content((1.05, 3.72), anchor: "east", small[TOP])
  content((4.5, 3.72), anchor: "west", small[栈顶，最后装进来的那个])
  content((4.5, 4.22), anchor: "west", small[上一次装进来的])
  content((0, 1.2), anchor: "north-west", box(width: 6.2cm, small[
    指令只说 ST(0)、ST(1)，说的是相对栈顶的位置。装入一个数会把 TOP 减一，
    取走一个数会把它加一，于是同一条指令在不同时刻作用在不同的物理寄存器上。]))

  // 右边：SSE 的寄存器
  content((7.0, 5.9), anchor: "west", small[SSE 的十六个 128 位寄存器各自独立])
  for i in range(0, 5) {
    let y = if i == 4 { 1.95 } else { 4.5 - i * 0.55 }
    rect((7.6, y), (11.6, y + 0.5), radius: 0.06, stroke: 0.8pt + ink, fill: grey)
    let name = if i == 4 { "xmm15" } else { "xmm" + str(i) }
    content((7.75, y + 0.25), anchor: "west", mono(name))
    rect((9.9, y), (11.6, y + 0.5), radius: 0.06,
      stroke: 0.8pt + accent, fill: accent.lighten(88%))
    content((10.75, y + 0.25), align(center, small[低 64 位]))
  }
  content((9.6, 2.78), anchor: "north", align(center, small[⋮]))
  content((7.0, 1.65), anchor: "north-west", box(width: 6.6cm, small[
    一个双精度数就放在低 64 位，高位不参与运算。指令直接点名用哪一个寄存器，
    次序随便排，寄存器分配因此和整数一样做。]))

  // 底下：实测
  content((0, 0.1), anchor: "north-west", box(width: 13.4cm, small[
    同一个 fp.c 编译两次，走 x87 的那一份 151 字节，走 SSE 的那一份 89 字节。
    差距的来源看得很清楚：x87 那一份里 17 条指令带 SIB、16 条带位移，循环体每一轮都要把
    中间结果存回栈上再读回来，因为能当累加器用的只有栈顶那一个位置；SSE 那一份只有 1 条带 SIB。
    另外，即使让编译器用 x87 算，参数仍然按约定装在 xmm 寄存器里，所以那一份里还夹着 7 条 SSE
    指令，专门负责把数从 xmm 经由内存搬进 x87 的栈。]))
})
