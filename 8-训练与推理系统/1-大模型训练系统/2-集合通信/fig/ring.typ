// 第 2 步：四个进程的环形全归约。每格是一段数据，格里的数字是这一段里已经加进了几个进程的贡献。
// 蓝色是归约散播结束时各进程手里已经加全的那一段。消息条数与字节数由 ../code/r2.c 实测。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 0.42
  let ch = 0.34
  // 一张 4x4 的表：行是进程，列是数据段，cnt(r, c) 给出格里的数字
  let grid(x0, y0, cnt, full) = {
    for r in range(4) {
      content((x0 - 0.1, y0 - r * ch - ch / 2), anchor: "east", tiny[#r])
      for c in range(4) {
        let v = cnt(r, c)
        let done = v == 4 and full(r, c)
        rect((x0 + c * cw, y0 - r * ch - ch), (x0 + c * cw + cw, y0 - r * ch),
          stroke: 0.4pt + if done { accent } else { ink },
          fill: if done { accent.lighten(60%) } else if v == 4 { accent.lighten(88%) }
            else { luma(255 - v * 12) })
        content((x0 + c * cw + cw / 2, y0 - r * ch - ch / 2), tiny[#v])
      }
    }
    for c in range(4) {
      content((x0 + c * cw + cw / 2, y0 + 0.12), anchor: "south", tiny[#c])
    }
  }
  grid(0.0, 0.0, (r, c) => 1, (r, c) => false)
  content((0.84, 0.52), anchor: "south", small[初始])
  grid(2.6, 0.0, (r, c) => if calc.rem(c - r + 4, 4) == 0 { 1 } else { 5 - calc.rem(c - r + 4, 4) },
    (r, c) => c == calc.rem(r + 1, 4))
  content((3.44, 0.52), anchor: "south", small[归约散播三步之后])
  grid(5.9, 0.0, (r, c) => 4, (r, c) => true)
  content((6.74, 0.52), anchor: "south", small[全收集三步之后])
  // 右边：环本身，每一步每个进程都在发也都在收
  let cx = 9.9
  let cy = -0.68
  let pos = ((cx, cy + 0.85), (cx + 0.85, cy), (cx, cy - 0.85), (cx - 0.85, cy))
  for i in range(4) {
    unit(draw, (pos.at(i).at(0) - 0.4, pos.at(i).at(1) - 0.2),
      (pos.at(i).at(0) + 0.4, pos.at(i).at(1) + 0.2), tiny[进程 #i], new: true)
  }
  for i in range(4) {
    let a = pos.at(i)
    let b = pos.at(calc.rem(i + 1, 4))
    line((a.at(0) + (b.at(0) - a.at(0)) * 0.42, a.at(1) + (b.at(1) - a.at(1)) * 0.42),
      (a.at(0) + (b.at(0) - a.at(0)) * 0.58, a.at(1) + (b.at(1) - a.at(1)) * 0.58),
      mark: arrow(accent), stroke: 0.9pt + accent)
  }
  content((cx, cy - 1.45), anchor: "north", tiny[四条链路同时在用])
  content((-0.7, -1.95), anchor: "north-west", note(11.6cm)[行是进程，列是数据段，格里的数字是这一段已经加进了几个进程的贡献。归约散播走 N−1 步，每步每个进程向后继发一段、从前驱收一段并加进自己的对应段，结束时每个进程手里有一段加全的数据（深蓝）；全收集再走 N−1 步，只搬不加。每步每个进程都只发 K/N，于是每个进程一共收发 2(N−1)K/N，四个进程实测 1.5 倍、八个进程 1.75 倍，与进程数几乎无关。])
})
