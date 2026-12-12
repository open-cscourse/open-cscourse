// 同一个值的各个字节在内存里按什么次序摆，以及这件事怎样咬跨机器传数据的程序。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 0.72
  // 画一排字节格，vals 是格子里的内容，hit 为真的那一格用蓝色
  let row(x, y, vals, hit: -1) = {
    for (k, v) in vals.enumerate() {
      rect((x + k * cw, y), (x + (k + 1) * cw, y + 0.5), radius: 0.05,
        stroke: (if k == hit { 1pt + accent } else { 0.6pt + ink }),
        fill: if k == hit { accent.lighten(85%) } else { grey })
      content((x + (k + 0.5) * cw, y + 0.25), mono(v))
    }
  }

  // 一个值与它的四个字节
  content((0, 5.65), anchor: "west",
    small[一个 32 位的值 #mono("0x01020304")，它的四个字节本身是有大小之分的])
  row(1.6, 5.0, ("01", "02", "03", "04"))
  content((1.6 + 2 * cw, 4.95), anchor: "north", small[最高位字节在左，最低位字节在右])

  // 两种摆法
  content((0, 4.1), anchor: "west", small[小端])
  row(1.6, 3.85, ("04", "03", "02", "01"), hit: 0)
  content((1.6 + 4 * cw + 0.2, 4.1), anchor: "west",
    small[最低位字节放在地址最低处，实测本机就是这一种])
  content((0, 3.3), anchor: "west", small[大端])
  row(1.6, 3.05, ("01", "02", "03", "04"), hit: 0)
  content((1.6 + 4 * cw + 0.2, 3.3), anchor: "west", small[最高位字节放在地址最低处])
  line((1.6, 2.85), (1.6 + 4 * cw, 2.85), mark: arrow(ink), stroke: 0.5pt + ink)
  content((1.6 + 4 * cw + 0.2, 2.85), anchor: "west", small[地址从 0 增到 3])

  // 一个长度为 1 的字段在两条路上的下场
  line((0, 2.3), (12.2, 2.3), stroke: (paint: luma(190), dash: "dashed", thickness: 0.5pt))
  content((0, 1.95), anchor: "west",
    small[一台小端机器要把长度 1 发给一台大端机器，收方按自己的次序把四个字节拼回去])
  content((0, 1.3), anchor: "west", small[照搬内存])
  row(1.6, 1.05, ("01", "00", "00", "00"))
  content((1.6 + 4 * cw + 0.3, 1.3), anchor: "west",
    small(text(fill: warn)[收方读出 #mono("16777216")]))
  content((0, 0.5), anchor: "west", small[按大端写])
  row(1.6, 0.25, ("00", "00", "00", "01"), hit: 3)
  content((1.6 + 4 * cw + 0.3, 0.5), anchor: "west",
    small(text(fill: accent)[收方读出 #mono("1")]))
})
