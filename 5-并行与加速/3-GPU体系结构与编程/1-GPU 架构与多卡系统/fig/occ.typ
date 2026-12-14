// 第 2 步：发射效率随驻留线程束条数的变化。实心点是 ../code/g2.c 测得的，
// 虚线是 min(1, 17W/261)，即“17 个发射槽去填 261 拍的依赖链”这个上界。
#import "common.typ": *
#show: base
#let X(w) = (calc.log(w, base: 2)) * 1.42
#let Y(u) = u * 4.2
#canvas(length: 1cm, {
  import draw: *
  for u in (0.0, 0.2, 0.4, 0.6, 0.8, 1.0) {
    line((0, Y(u)), (X(64.0), Y(u)), stroke: 0.3pt + luma(225))
    content((-0.15, Y(u)), anchor: "east", tiny[#calc.round(u * 100) %])
  }
  for wv in (1, 2, 4, 8, 16, 32, 64) {
    line((X(wv * 1.0), 0), (X(wv * 1.0), -0.1), stroke: 0.6pt + ink)
    content((X(wv * 1.0), -0.18), anchor: "north", tiny[#wv])
  }
  line((0, 0), (X(64.0) + 0.3, 0), stroke: 0.9pt + ink, mark: arrow(ink))
  line((0, 0), (0, Y(1.0) + 0.4), stroke: 0.9pt + ink, mark: arrow(ink))
  content((X(8.0), -0.5), anchor: "north", small[驻留的线程束条数 W（对数坐标）])
  content((-0.7, Y(1.0) + 0.42), anchor: "south-west", small[发射效率])
  // 上界
  let bound = ()
  for i in range(0, 61) {
    let wv = calc.pow(2.0, i * 0.1)
    bound.push((X(wv), Y(calc.min(1.0, 17.0 * wv / 261.0))))
  }
  line(..bound, stroke: (paint: ink, thickness: 1pt, dash: "dashed"))
  // 实测
  let rr = ((1, 0.065), (2, 0.130), (4, 0.258), (8, 0.415), (16, 0.596), (32, 0.764),
    (64, 0.889))
  let two = ((8, 0.515), (16, 0.995), (32, 0.995), (64, 0.996))
  line(..rr.map(((wv, u)) => (X(wv * 1.0), Y(u))), stroke: 1.2pt + warn)
  for (wv, u) in rr { circle((X(wv * 1.0), Y(u)), radius: 0.075, fill: warn, stroke: none) }
  line(..two.map(((wv, u)) => (X(wv * 1.0), Y(u))), stroke: 1.2pt + accent)
  for (wv, u) in two { circle((X(wv * 1.0), Y(u)), radius: 0.075, fill: accent, stroke: none) }
  // 图例
  let legend = ((accent, false, [分成 4 个一组轮转，16 条就够]),
    (warn, false, [在全部槽位上轮询]), (ink, true, [上界 min(1, 17W/261)]))
  for (i, (col, dash, name)) in legend.enumerate() {
    let y = Y(0.88) - i * 0.33
    line((X(1.1), y), (X(1.9), y),
      stroke: (paint: col, thickness: 1.2pt, dash: if dash { "dashed" } else { none }))
    content((X(2.0), y), anchor: "west", tiny(name))
  }
  line((X(16.0), 0), (X(16.0), Y(1.0)), stroke: (paint: luma(140), thickness: 0.6pt,
    dash: "dashed"))
  content((X(16.0) + 0.1, Y(1.04)), anchor: "south-west", tiny[
    17 × 16 = 272 ≥ 261，\ 16 条线程束刚好填得满])
  content((0, -0.95), anchor: "north-west", small[
    轮询调度让所有线程束在同一拍发出取数，于是它们也在同一拍一起等，
    加到 64 个槽位也只走到 88.9%。])
})
