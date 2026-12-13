// 重定位就是按类型给出的式子算一个数，再把它填进那几个字节。
// 这里的 S、A、P 与算出来的 0xb 都由 ../code/build/mylink 打印，测试脚本逐字核对。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let ar = arrow(ink)
  let ab = arrow(accent)
  content((6.0, 4.9), anchor: "south", [`R_X86_64_PLT32` 填一个 `word32`，值是 $S + A - P$])

  // 三个输入量
  content((0.0, 4.3), anchor: "west", small[$S$ 符号的最终地址])
  content((0.0, 3.8), anchor: "west", small[$A$ 重定位项里的加数])
  content((0.0, 3.3), anchor: "west", small[$P$ 被改写的那四个字节的地址])
  content((4.3, 4.3), anchor: "west", small(mono("0x401088")))
  content((4.3, 3.8), anchor: "west", small(mono("-4")))
  content((4.3, 3.3), anchor: "west", small(mono("0x401079")))
  content((6.3, 3.8), anchor: "west",
    small[$0 x 401088 - 4 - 0 x 401079 = 0 x b$])

  // 改之前
  content((0.0, 2.5), anchor: "west", small[链接前，`.text` 偏移 9])
  cells(draw, 4.3, 2.2, 0.68, 0.6, ("e8", "00", "00", "00", "00"), bad: (1, 2, 3, 4))
  content((7.9, 2.5), anchor: "west", small(text(fill: warn)[`call` 的目标是下一条指令]))

  line((5.8, 2.2), (5.8, 1.7), stroke: 1pt + accent, mark: ab)
  content((5.95, 1.95), anchor: "west", small(text(fill: accent)[把 0xb 按小端填进去]))

  // 改之后
  content((0.0, 1.0), anchor: "west", small[链接后，地址 0x401079])
  cells(draw, 4.3, 0.7, 0.68, 0.6, ("e8", "0b", "00", "00", "00"), hit: (1, 2, 3, 4))
  content((7.9, 1.0), anchor: "west",
    small(text(fill: accent)[下一条指令在 0x40107d，\ 加上 0xb 正好是 `scale` 所在的 0x401088]))
})
