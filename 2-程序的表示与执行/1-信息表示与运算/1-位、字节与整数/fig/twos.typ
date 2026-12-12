// 补码只改了最高位的权重，于是同一个二进制加法器对有符号数也处处正确。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 0.78
  let x0 = 2.3
  let w = ("-128", "64", "32", "16", "8", "4", "2", "1")
  let bits = ("1", "1", "0", "0", "1", "0", "0", "0")
  content((0, 5.85), anchor: "west",
    small[补码与无符号的唯一差别，是最高位的权重带了个负号])
  for (k, b) in bits.enumerate() {
    let x = x0 + k * cw
    let hit = k == 0
    rect((x, 4.75), (x + cw, 5.2), radius: 0.05,
      stroke: (if hit { 1pt + accent } else { 0.6pt + ink }),
      fill: if hit { accent.lighten(85%) } else { grey })
    content((x + cw / 2, 4.97), mono(b))
    content((x + cw / 2, 5.26), anchor: "south",
      small(text(fill: if hit { accent } else { ink }, w.at(k))))
  }
  content((x0 - 0.15, 4.97), anchor: "east", mono("0xc8"))
  content((x0 + 8 * cw + 0.25, 4.97), anchor: "west",
    small[无符号读是 200，补码读是 #sym.minus 56])

  // 同一个加法器跑三种编码，答对了多少
  content((0, 4.1), anchor: "west",
    small[把两个位模式当成无符号数相加、进位扔掉，再按各自的约定解回来，看它答对多少])
  let rows = (
    ("原码", 48769, 8638),
    ("反码", 48769, 24766),
    ("补码", 49152, 49152),
  )
  let bx = 2.3
  let bw = 6.4
  for (k, (name, total, good)) in rows.enumerate() {
    let y = 3.3 - k * 0.62
    let hit = k == 2
    content((bx - 0.2, y + 0.22), anchor: "east", small(name))
    rect((bx, y), (bx + bw, y + 0.44), stroke: 0.6pt + ink, fill: grey)
    rect((bx, y), (bx + bw * good / total, y + 0.44),
      stroke: 0.7pt + (if hit { accent } else { warn }),
      fill: if hit { accent.lighten(80%) } else { warn.lighten(85%) })
    content((bx + bw + 0.25, y + 0.22), anchor: "west",
      small[#total 对里答对 #good，#calc.round(100.0 * good / total, digits: 1)%])
  }
})
