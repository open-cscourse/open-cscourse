// 一次访存在不同情形下需要的内存访问次数：蓝色的是为了翻译而多读的页表项。
#import "common.typ": *
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)
#canvas(length: 0.75cm, {
  import draw: *
  let rows = (
    ([TLB 命中], 0),
    ([TLB 缺失，Sv32（两级）], 2),
    ([TLB 缺失，Sv39（三级）], 3),
    ([TLB 缺失，Sv48（四级）], 4),
  )
  for (k, (name, n)) in rows.enumerate() {
    let y = -k * 1.2
    content((-0.2, y + 0.4), anchor: "east", name)
    let x = 0
    for i in range(n) {
      rect((x, y), (x + 2.2, y + 0.8), stroke: 0.8pt + white, fill: accent.lighten(35%))
      content((x + 1.1, y + 0.4), text(size: 6.5pt, fill: white, weight: "bold")[读第 #(n - 1 - i) 级])
      x += 2.2
    }
    rect((x, y), (x + 2.2, y + 0.8), stroke: 0.8pt + white, fill: ink.lighten(30%))
    content((x + 1.1, y + 0.4), text(size: 6.5pt, fill: white, weight: "bold")[访问数据])
    content((x + 2.4, y + 0.4), anchor: "west", small[#(n + 1) 次访存])
  }
})
