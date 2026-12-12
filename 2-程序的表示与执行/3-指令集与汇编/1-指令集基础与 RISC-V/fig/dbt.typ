// 动态二进制翻译：另一套指令集的程序，翻译成本机指令之后在同一台状态机上跑出同样的结果。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 源程序里的一条指令
  content((0, 6.05), anchor: "west", small[tCISC 的一条指令，五个字节])
  fields(draw, 0, 5.1, 4.6, 0.6, ((1, [03]), (1, [03]), (1, [01]), (2, [fc 17])), bits: false)
  content((0.575, 4.95), anchor: "north", align(center, small[操作码]))
  content((1.725, 4.95), anchor: "north", align(center, small[r0, r3]))
  content((2.875, 4.95), anchor: "north", align(center, small[变址 r1]))
  content((4.025, 4.95), anchor: "north", align(center, small[偏移 0x17fc]))
  content((0, 4.05), anchor: "west", mono[addx r0, 0x17fc(r3, r1*4)])
  content((0, 3.5), anchor: "west", small[把 r3 加 r1 乘 4 再加偏移处的那个字加到 r0 上])

  // 翻译器
  unit(draw, (5.3, 4.5), (8.6, 5.7), align(center, [翻译器\ 一条源指令展开成\ 若干条本机指令]),
    new: true)
  line((4.7, 5.1), (5.3, 5.1), stroke: 0.9pt + accent, mark: arrow(accent))
  line((8.6, 5.1), (9.2, 5.1), stroke: 0.9pt + accent, mark: arrow(accent))
  unit(draw, (5.3, 3.0), (8.6, 4.2), align(center, [状态的对应\ r0 到 r7 对应 x8 到 x15\ 存储器逐字节对应]),
    new: true, bg: white)
  line((6.95, 4.5), (6.95, 4.2), stroke: 0.9pt + accent, mark: both(accent))

  // 翻译结果
  content((9.2, 6.05), anchor: "west", small[八条本机指令，三十二字节])
  rect((9.2, 2.6), (13.4, 5.7), radius: 0.1, stroke: 1pt + accent, fill: accent.lighten(92%))
  let lines = ("add  x5, x9, x9", "add  x5, x5, x5", "add  x5, x5, x11", "lui  x6, 1",
               "addi x6, x6, 2044", "add  x5, x5, x6", "lw   x6, 0(x5)", "add  x8, x8, x6")
  for (i, l) in lines.enumerate() {
    content((9.4, 5.45 - i * 0.37), anchor: "west", text(fill: accent, mono(l)))
  }

  // 底下的实测
  rect((0, 0.4), (13.4, 2.1), radius: 0.1, stroke: 0.8pt + ink, fill: grey)
  content((0.2, 1.85), anchor: "north-west", small[
    整段程序有源程序 7 条指令 26 字节，翻译出 15 条指令 60 字节；])
  content((0.2, 1.4), anchor: "north-west", small[
    源程序直接解释要执行 25 条指令，翻译之后要执行 104 条，两边都在地址 0x300 存下同一个 55。])
  content((0.2, 0.95), anchor: "north-west", small[
    翻译成立的条件只有一个，就是两套指令集的状态能够对应起来，而且每条源指令的效果都能用本机指令做出来。])
})
