// 第 2 步：工作高效扫描的两趟三阶段。蓝色是上行求出的段和与由它算出的基值。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let w = 0.45
  let seg = 4
  let x0 = 1.9
  let labs = ((3, 1, 4, 1), (5, 9, 2, 6), (5, 3, 5, 8), (9, 7, 9, 3))
  let sums = (9, 22, 21, 28)
  let bases = (0, 9, 31, 52)
  let stage(y, lab) = { content((x0 - 0.25, y + 0.17), anchor: "east", small(lab)) }
  // 第一行：输入，按段划分
  for g in range(4) {
    for i in range(seg) {
      let x = x0 + (g * (seg + 0.45) + i) * w
      rect((x, 3.2), (x + w, 3.54), stroke: 0.6pt + ink, fill: grey)
      content((x + w / 2, 3.37), tiny[#labs.at(g).at(i)])
    }
  }
  stage(3.2, [输入])
  // 上行：每段求和
  for g in range(4) {
    let cx = x0 + (g * (seg + 0.45) + seg / 2) * w
    line((cx, 3.2), (cx, 2.84), stroke: 0.7pt + accent, mark: arrow(accent))
    rect((cx - 0.3, 2.5), (cx + 0.3, 2.84), stroke: 0.9pt + accent,
      fill: accent.lighten(85%))
    content((cx, 2.67), tiny[#sums.at(g)])
  }
  stage(2.5, [上行：段和])
  // 中间：段和的排除式扫描
  for g in range(4) {
    let cx = x0 + (g * (seg + 0.45) + seg / 2) * w
    line((cx, 2.5), (cx, 2.14), stroke: 0.7pt + accent, mark: arrow(accent))
    rect((cx - 0.3, 1.8), (cx + 0.3, 2.14), stroke: 0.9pt + accent,
      fill: accent.lighten(70%))
    content((cx, 1.97), tiny[#bases.at(g)])
  }
  stage(1.8, [基值])
  content((x0 + 4 * (seg + 0.45) * w - 0.2, 1.97), anchor: "west",
    tiny[只有 $p$ 项，串行做掉])
  // 下行：以基值为初值扫描各段
  let run = ()
  for g in range(4) {
    let s = bases.at(g)
    for i in range(seg) {
      s = s + labs.at(g).at(i)
      let x = x0 + (g * (seg + 0.45) + i) * w
      rect((x, 1.1), (x + w, 1.44), stroke: 0.6pt + ink, fill: accent.lighten(92%))
      content((x + w / 2, 1.27), tiny[#s])
    }
    let cx = x0 + (g * (seg + 0.45) + seg / 2) * w
    line((cx, 1.8), (cx, 1.44), stroke: 0.7pt + accent, mark: arrow(accent))
  }
  stage(1.1, [下行：输出])
  content((0, 0.72), anchor: "north-west", box(width: 13.6cm, small[
    第 $i$ 项的值只要知道它所在那一段之前全部元素的和就能在段内独立算出来，
    于是扫描变成一次归约加一次扫描加一次带初值的扫描。加法做了两遍，一共 $2n$ 次，
    深度则从 $n-1$ 降到 $n slash p + log_2 p$。上行那一趟是归约，次序可以改；
    下行那一趟是一条真正的链，改不了。]))
})
