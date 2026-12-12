// IA32 与 x86-64 的参数传递对照，以及同一段源码编出来的两份代码。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左边：IA32 把参数压在栈上
  content((0, 6.2), anchor: "west", small[IA32 把参数一律压在调用者的栈帧里])
  for (i, name) in ([返回地址], [第 1 个], [第 2 个], [第 3 个]).enumerate() {
    let y = 5.0 - i * 0.5
    rect((0.6, y), (3.4, y + 0.45), radius: 0.06, stroke: 0.8pt + ink, fill: grey)
    content((2.0, y + 0.225), align(center, small(name)))
  }
  line((0.35, 5.22), (0.55, 5.22), mark: arrow(accent), stroke: 1pt + accent)
  content((0.3, 5.22), anchor: "east", small[esp])
  content((3.6, 4.0), anchor: "west", small[从右往左压])
  content((0, 3.3), anchor: "north-west", box(width: 6.2cm, small[
    整数与指针的返回值放在 eax 里，浮点的返回值留在 x87 栈顶的 st(0) 上，
    由调用者负责取走。只有 8 个通用寄存器可用，编译器常常留不住中间值。]))

  // 右边：x86-64 把参数装进寄存器
  content((7.0, 6.2), anchor: "west", small[x86-64 把前几个参数装在寄存器里])
  let regs = (("rdi", "rsi", "rdx"), ("rcx", "r8", "r9"))
  for (r, row) in regs.enumerate() {
    for (c, name) in row.enumerate() {
      let x = 7.0 + c * 1.5
      let y = 5.0 - r * 0.6
      rect((x, y), (x + 1.3, y + 0.5), radius: 0.06,
        stroke: 0.8pt + accent, fill: accent.lighten(88%))
      content((x + 0.65, y + 0.25), align(center, mono(name)))
    }
  }
  content((11.7, 5.25), anchor: "west", small[整数])
  rect((7.0, 3.5), (8.3, 4.0), radius: 0.06, stroke: 0.8pt + accent,
    fill: accent.lighten(88%))
  content((7.65, 3.75), align(center, mono("xmm0")))
  content((8.5, 3.75), anchor: "west", small[到 `xmm7`，传浮点，一共八个])
  content((7.0, 3.3), anchor: "north-west", box(width: 6.6cm, small[
    整数返回值在 rax 里，浮点返回值在 xmm0 里。多出来的参数仍然压栈，调用时栈指针要 16 字节
    对齐，栈指针下面还留着 128 字节的红区，叶子函数可以直接用而不必挪栈指针。]))

  // 底下：同一段 prog.c 的两份代码
  let bar(y, name, n, bytes, w, new) = {
    content((2.1, y + 0.25), anchor: "east", small(name))
    rect((2.3, y), (2.3 + w, y + 0.5), radius: 0.06,
      stroke: 0.8pt + (if new { accent } else { ink }),
      fill: if new { accent.lighten(88%) } else { grey })
    content((2.3 + w + 0.25, y + 0.25), anchor: "west",
      small[#n 条指令，#bytes 字节])
  }
  content((0, 1.95), anchor: "west", small[同一个 prog.c，编成两种代码有多大])
  bar(1.2, [x86-64], [115], [305], 305 * 0.0125, true)
  bar(0.55, [IA32], [199], [550], 550 * 0.0125, false)
  content((0, 0.25), anchor: "north-west", box(width: 13.4cm, small[
    IA32 这一份多花了 84 条指令与 245 字节，多出来的几乎全是把值存回栈上再读回来的访存指令：
    它有 55 条指令带 SIB、50 条带位移，而 x86-64 那一份只有 7 条与 2 条。
    x86-64 每条指令平均 2.65 字节，比 IA32 的 2.76 字节还短一点，
    可见 REX 那一个字节远不如多出来的八个寄存器值钱。]))
})
