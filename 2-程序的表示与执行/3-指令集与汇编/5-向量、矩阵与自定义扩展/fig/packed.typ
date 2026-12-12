// 一个 128 位寄存器按 32 位切成四个分道，一条打包指令让四个分道各做一次同样的运算。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let lw = 2.2
  let gap = 0.12
  let bits = ("127:96", "95:64", "63:32", "31:0")
  // 画一行寄存器：四个分道，每个分道里写一个元素
  let reg(y, name, items, new: false, showbits: false) = {
    content((-0.2, y + 0.3), anchor: "east", mono(name))
    for j in range(4) {
      let x = j * (lw + gap)
      rect((x, y), (x + lw, y + 0.6), radius: 0.06,
        stroke: 0.9pt + if new { accent } else { ink },
        fill: if new { accent.lighten(88%) } else { grey })
      content((x + lw / 2, y + 0.3), mono(items.at(j)))
      if showbits { content((x + lw / 2, y + 0.72), text(size: 5.5pt, fill: ink, bits.at(j))) }
    }
  }
  reg(4.0, "xmm0", ("x[i+3]", "x[i+2]", "x[i+1]", "x[i]"), showbits: true)
  reg(3.0, "xmm1", ("y[i+3]", "y[i+2]", "y[i+1]", "y[i]"))
  reg(1.5, "xmm0", ("p[i+3]", "p[i+2]", "p[i+1]", "p[i]"), new: true)
  reg(0.2, "xmm2", ("acc3", "acc2", "acc1", "acc0"), new: true)
  // 四个乘法器与四个加法器
  for j in range(4) {
    let cx = j * (lw + gap) + lw / 2
    line((cx, 3.0), (cx, 2.72), stroke: 0.8pt + accent, mark: arrow(accent))
    circle((cx, 2.55), radius: 0.17, stroke: 0.9pt + accent, fill: accent.lighten(80%))
    content((cx, 2.55), text(size: 6pt, fill: accent)[×])
    line((cx, 2.38), (cx, 2.1), stroke: 0.8pt + accent, mark: arrow(accent))
    line((cx, 1.5), (cx, 1.22), stroke: 0.8pt + accent, mark: arrow(accent))
    circle((cx, 1.05), radius: 0.17, stroke: 0.9pt + accent, fill: accent.lighten(80%))
    content((cx, 1.05), text(size: 6pt, fill: accent)[+])
    line((cx, 0.88), (cx, 0.8), stroke: 0.8pt + accent, mark: arrow(accent))
  }
  content((9.3 + 0.2, 2.55), anchor: "west", text(size: 6.5pt, fill: accent)[一条 `mulps`])
  content((9.3 + 0.2, 1.05), anchor: "west", text(size: 6.5pt, fill: accent)[一条 `addps`])
  content((-0.9, 4.95), anchor: "west", small[128 位寄存器按 32 位切成四个分道])
})
