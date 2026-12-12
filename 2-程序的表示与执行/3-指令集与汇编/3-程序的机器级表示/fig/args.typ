// System V AMD64 ABI 规定的参数位置与返回值位置。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((0, 5.4), anchor: "west", small[前六个整数或指针参数按这个次序装进寄存器])
  let regs = ("rdi", "rsi", "rdx", "rcx", "r8", "r9")
  for (k, r) in regs.enumerate() {
    let x = 0.2 + k * 1.55
    unit(draw, (x, 4.6), (x + 1.4, 5.1), mono(r), new: true)
    content((x + 0.7, 4.5), anchor: "north", small[第 #(k + 1) 个])
  }
  content((9.8, 4.85), anchor: "west", small[浮点参数另走 `xmm0` 到 `xmm7`])

  content((0, 3.6), anchor: "west", small[第七个起走栈。被调用的函数看到的是下面这样])
  let slot = (
    ([填充 8 字节], "+32", false),
    ([第 9 个参数], "+24", true),
    ([第 8 个参数], "+16", true),
    ([第 7 个参数], "+8", true),
    ([`call` 压入的返回地址], "0", false),
  )
  for (k, (name, off, new)) in slot.enumerate() {
    let y = 2.9 - k * 0.52
    unit(draw, (1.3, y), (5.3, y + 0.48), small(name), new: new)
    content((1.2, y + 0.24), anchor: "east", mono(off + "(%rsp)"))
  }
  line((5.6, 2.9), (5.6, 3.38), mark: arrow(ink), stroke: 0.8pt + ink)
  content((5.75, 3.2), anchor: "west", small[地址变高])
  content((5.6, 1.06), anchor: "west", small[栈指针指在这里])
  content((0, 0.0), anchor: "west",
    small[每个参数都占满一个八字节，`call` 之前栈指针必须是 16 的倍数，所以上面补了一格])

  // 返回值的三种情形
  content((0, -0.9), anchor: "west", small[返回值按类型的大小分成三种情形])
  let ret = (
    ([8 字节以内], mono("%rax"), [整个结构体装在一个寄存器里]),
    ([9 到 16 字节], mono("%rax") + small[ 与 ] + mono("%rdx"), [占两个寄存器]),
    ([超过 16 字节], mono("%rdi") + small[ 传地址], [调用者备好空间，地址再从 `%rax` 回来]),
  )
  for (k, (size, where, note)) in ret.enumerate() {
    let y = -1.6 - k * 0.52
    unit(draw, (0.2, y), (2.3, y + 0.48), small(size))
    unit(draw, (2.6, y), (5.3, y + 0.48), where, new: true)
    content((5.6, y + 0.24), anchor: "west", small(note))
  }
})
