// 本机实测：过滤器的长度要不要花钱，取决于判定是不是只看调用号。
// 数据由 ../code/obs.c 测得，横轴是过滤器的指令条数（非线性刻度，只标出测点）。
#import "common.typ": *
#show: base
#let pts = ((5, 880, 963), (65, 877, 963), (605, 873, 1170), (2005, 872, 1722))
#canvas(length: 1cm, {
  import draw: *
  let x0 = 1.2
  let xs = (0.0, 1.5, 3.3, 5.1)
  let y = v => (v - 800) / 1000 * 4.2
  // 坐标轴
  line((x0 - 0.3, y(800)), (x0 + 5.8, y(800)), stroke: 0.9pt + ink, mark: arrow(ink))
  line((x0 - 0.3, y(800)), (x0 - 0.3, y(1800)), stroke: 0.9pt + ink, mark: arrow(ink))
  for v in (800, 1000, 1200, 1400, 1600, 1800) {
    line((x0 - 0.42, y(v)), (x0 - 0.3, y(v)), stroke: 0.7pt + ink)
    content((x0 - 0.5, y(v)), anchor: "east", tiny[#v])
  }
  content((x0 - 0.3, y(1800) + 0.1), anchor: "south", small[一次 getppid 的纳秒数])
  for (i, p) in pts.enumerate() {
    content((x0 + xs.at(i), y(800) - 0.12), anchor: "north", tiny[#p.at(0)])
  }
  content((x0 + 2.5, y(800) - 0.5), anchor: "north", small[过滤器指令条数])
  // 不装过滤器的基线
  line((x0 - 0.3, y(846)), (x0 + 5.6, y(846)), stroke: (dash: "dashed", paint: ink, thickness: 0.7pt))
  content((x0 + 5.6, y(846)), anchor: "west", tiny[不装过滤器\ 846 纳秒])
  // 两条线
  for (k, col, name, lx, ly) in ((1, accent, "判定只看调用号，872 到 880 纳秒", 3.3, 985),
                                 (2, warn, "判定还要看参数", 2.2, 1420)) {
    let prev = none
    for (i, p) in pts.enumerate() {
      let q = (x0 + xs.at(i), y(p.at(k)))
      if prev != none { line(prev, q, stroke: 1.1pt + col) }
      circle(q, radius: 0.09, fill: col, stroke: none)
      if k == 2 { content((q.at(0), q.at(1) + 0.2), anchor: "south", tiny(text(fill: col)[#p.at(k)])) }
      prev = q
    }
    content((x0 + lx, y(ly)), anchor: "center", small(text(fill: col, name)))
  }
  content((x0 - 0.3, y(800) - 0.75), anchor: "north-west", box(width: 11.2cm, tiny[
    蓝线之所以是平的，是因为内核在装载时就把“这个调用号的判定与参数无关”算了出来，
    记进一张位图，此后这个调用号根本不执行过滤器；红线那边位图用不上，
    六十条到两千条比较多出来的 759 纳秒合每条 0.39 纳秒，正是编译成本机指令的量级。]))
})
