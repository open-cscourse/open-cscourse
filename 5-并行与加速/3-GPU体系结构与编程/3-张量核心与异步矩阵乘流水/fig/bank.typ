// 取 B 的片段时，一块 16×16 的 256 个字按共享存储的行宽落在 32 个存储体上。横轴是存储体
// 编号，纵轴是落在这个存储体上的字数；最高的那根决定这条指令要占住端口几拍。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let panel(ox, pitch, lab, good) = {
    let cnt = (0,) * 32
    for r in range(16) {
      for c in range(16) {
        let b = calc.rem(r * pitch + c, 32)
        cnt.at(b) = cnt.at(b) + 1
      }
    }
    let worst = calc.max(..cnt)
    let col = if good { accent } else { warn }
    line((ox, 0), (ox + 3.3, 0), stroke: 0.7pt + ink)
    line((ox, 0), (ox, 2.0), stroke: 0.7pt + ink)
    for b in range(32) {
      let h = cnt.at(b) / 16.0 * 1.8
      rect((ox + 0.03 + b * 0.1, 0), (ox + 0.095 + b * 0.1, h), stroke: none, fill: col)
    }
    line((ox, 0.9), (ox + 3.3, 0.9), stroke: (paint: luma(150), thickness: 0.4pt,
      dash: "dashed"))
    content((ox + 3.34, 0.9), anchor: "west", tiny[8])
    content((ox + 1.65, 2.25), small(lab))
    content((ox + 1.65, -0.3), text(fill: col, tiny[最拥挤的存储体上 #worst 个字，这条指令占 #worst 拍]))
    content((ox - 0.1, 2.0), anchor: "east", tiny[字数])
  }
  panel(0, 32, [行宽 32], false)
  panel(4.0, 33, [行宽 33], false)
  panel(8.0, 34, [行宽 34], true)
  content((6.0, -0.85), anchor: "north",
    tiny[存储体编号（第 r 行第 c 列的字落在第 (r × 行宽 + c) mod 32 个存储体上）])
})
