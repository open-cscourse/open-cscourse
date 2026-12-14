// 第 3 步：固定规模时加速比随串行比例的变化。横轴是串行段占串行执行时间的比例，
// 实心点是 ../code/p3.c 用四条线程测出来的，两条曲线是同一个式子分别代入 P = 4
// 和代入这台机器在并行段上真给得出的 2.08 倍。
#import "common.typ": *
#show: base
#let fs = (0.0, 0.01, 0.02, 0.05, 0.10, 0.20, 0.50)
#let meas = (2.08, 2.08, 2.02, 1.97, 1.86, 1.71, 1.36)
#canvas(length: 1cm, {
  import draw: *
  let x(f) = 9.0 * calc.pow(f, 0.45)           // 横轴压缩，小比例那一段才看得清
  let y(s) = 0.52 * s
  line((0, 0), (x(0.5) + 0.5, 0), stroke: 0.8pt + ink, mark: arrow(ink))
  line((0, 0), (0, 2.5), stroke: 0.8pt + ink, mark: arrow(ink))
  for f in fs {
    line((x(f), -0.08), (x(f), 0), stroke: 0.7pt + ink)
    content((x(f), -0.14), anchor: "north", tiny[#calc.round(f * 100, digits: 0)%])
  }
  content((x(0.5) / 2, -0.52), anchor: "north", small[串行段占串行执行时间的比例])
  for v in (0, 1, 2, 3, 4) {
    line((-0.08, y(v)), (0, y(v)), stroke: 0.7pt + ink)
    content((-0.14, y(v)), anchor: "east", tiny[#v])
  }
  content((-0.1, 2.55), anchor: "south-east", small[加速比])
  // 代入 P = 4 的曲线
  let curve(sig, col, dash) = {
    let pts = ()
    for k in range(0, 101) {
      let f = 0.5 * calc.pow(k / 100, 2.3)
      pts.push((x(f), y(1 / (f + (1 - f) / sig))))
    }
    for i in range(pts.len() - 1) {
      line(pts.at(i), pts.at(i + 1), stroke: (paint: col, thickness: 1pt, dash: dash))
    }
  }
  curve(4.0, luma(150), "dashed")
  curve(2.08, accent, none)
  content((x(0.02), y(3.9)), anchor: "west", tiny(text(fill: luma(110))[代入 $P = 4$]))
  content((x(0.03), y(2.25)), anchor: "west", tiny(text(fill: accent)[
    代入并行段实得的 2.08 倍]))
  for i in range(fs.len()) {
    circle((x(fs.at(i)), y(meas.at(i))), radius: 0.055, fill: warn, stroke: none)
  }
  content((x(0.5) + 0.12, y(1.36)), anchor: "west", tiny(text(fill: warn)[实测 1.36]))
  content((-0.7, -0.85), anchor: "north-west", box(width: 10.5cm, small[
    实测点整齐地落在下面那条线上：定律的形状是对的，代进去的那个数不该是处理器个数，
    而该是这台机器在并行段上真给得出的加速比。串行段只占 5% 时加速比已经从 2.08 掉到 1.97。]))
})
