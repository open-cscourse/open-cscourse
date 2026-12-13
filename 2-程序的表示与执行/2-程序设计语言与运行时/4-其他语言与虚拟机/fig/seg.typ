// 内存段怎样落到真实地址上：三个浮动段查基址寄存器，静态区的基址是常数。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let h = 0.45
  let w = 3.6
  // 左边：整块内存的分区，自下而上就是地址从低到高
  let rows = (
    ([#mono("RAM[0..3]")：#mono("SP LCL ARG THIS")], false),
    ([#mono("RAM[16..255]")：#mono("static") 段], false),
    ([#mono("RAM[256..]")：栈], true),
    ([#mono("RAM[4096..]")：堆], false),
  )
  for (k, r) in rows.enumerate() {
    unit(draw, (0, k * (h + 0.08)), (w, k * (h + 0.08) + h), small(r.at(0)), new: r.at(1))
  }
  content((w / 2, 4 * (h + 0.08) + 0.5), small[一块 65536 个字的内存])

  // 右边：local 段浮在栈里，基址在 RAM[1]
  let bx = 5.6
  stack(draw, bx, 0.2, 1.4, 0.38,
    ("…", "local 0", "local 1", "local 2", "…"), hit: (3,),
    labels: ("", [#mono("LCL") + 0], "", [#mono("LCL") + 2], ""))
  content((bx + 0.7, 2.6), small[#mono("push local 2") 取的是 #mono("RAM[RAM[1] + 2]")])
  line((w + 0.1, 1.3), (bx - 0.1, 1.0), stroke: 0.8pt + accent, mark: arrow(accent))
  content((w + 0.35, 1.5), anchor: "south-west", small(text(fill: accent)[基址在 #mono("RAM[1]")]))
})
