// 左：事件驱动的计算只在有脉冲时发生。右：专用化换来的每次运算能量。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  content((2.5, 5.1), strong(small[有脉冲才算]))
  // 四条通道上的事件流
  let evs = ((0.4, 1.6, 2.9), (1.1, 3.4), (0.7, 2.0, 2.4, 3.8), (2.6,))
  for ch in range(4) {
    let y = 4.1 - ch * 0.62
    line((0.9, y), (4.8, y), stroke: 0.6pt + ink)
    content((0.78, y), anchor: "east", text(size: 5.5pt)[通道 #ch])
    for t in evs.at(ch) {
      line((1.0 + t, y), (1.0 + t, y + 0.38), stroke: 1.4pt + accent)
      circle((1.0 + t, y + 0.38), radius: 0.07, fill: accent, stroke: none)
    }
  }
  line((0.9, 1.35), (4.9, 1.35), stroke: 0.6pt + ink, mark: arrow(ink))
  content((4.9, 1.2), anchor: "north-east", text(size: 5pt)[时间])
  content((0.9, 0.95), anchor: "north-west",
    text(size: 5.5pt)[有脉冲就把权重累加到膜电位上，没有脉冲的那些拍什么也不做])
  // 右：专用化换来的每次运算能量
  let bx = 6.2
  content((bx + 2.8, 5.1), strong(small[每次运算的能量]))
  let rungs = (
    ([能效型 RISC-V 核], [8 位], [20 pJ]),
    ([面向信号处理的指令集扩展], [8 位], [1 到 2 pJ]),
    ([可配置的专用数据通路], [4 位], [50 到 100 fJ]),
    ([完全专用的数据通路], [三值], [5 到 10 fJ]),
  )
  for (i, (name, prec, e)) in rungs.enumerate() {
    let y = 4.0 - i * 0.92
    rect((bx + i * 0.3, y), (bx + i * 0.3 + 3.8, y + 0.58), radius: 0.08,
      fill: accent.lighten((92 - i * 12) * 1%), stroke: 0.7pt + accent)
    content((bx + i * 0.3 + 0.12, y + 0.29), anchor: "west", text(size: 5.5pt, name))
    content((bx + i * 0.3 + 3.68, y + 0.29), anchor: "east", text(size: 5.5pt, prec))
    content((bx + i * 0.3 + 3.95, y + 0.29), anchor: "west", text(size: 6pt, weight: "bold", e))
    if i < 3 {
      line((bx + i * 0.3 + 0.5, y), (bx + i * 0.3 + 0.5, y - 0.34),
        stroke: 0.8pt + ink, mark: arrow(ink))
      content((bx + i * 0.3 + 0.62, y - 0.17), anchor: "west",
        text(size: 5pt)[每一级省下 10 到 20 倍])
    }
  }
})
