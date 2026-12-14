// 把四步放在同一张屋顶线上。横轴是算术强度，纵轴是真的做成的乘加速率，两根屋顶一根是
// 访存端口（每拍一个 32 字节事务），一根是发射带宽（每 32 次乘加要发 3 条指令）。
// 四个点的坐标全部由 ../code/ 下的模型机测得。
#import "common.typ": *
#show: base
#let X(v) = (calc.log(v) + 2.0) / 3.0 * 8.4
#let Y(v) = (calc.log(v) + 0.4) / 2.0 * 5.0
#canvas(length: 1cm, {
  import draw: *
  // 网格与刻度
  for e in (-2, -1, 0, 1) {
    let v = calc.pow(10.0, e)
    line((X(v), 0), (X(v), Y(40.0)), stroke: 0.3pt + luma(228))
    content((X(v), -0.15), anchor: "north", tiny[#if e < 0 { [0.#("0" * (-e - 1))1] } else { [#calc.pow(10, e)] }])
  }
  for v in (1.0, 4.0, 16.0, 32.0) {
    line((0, Y(v)), (X(10.0), Y(v)), stroke: 0.3pt + luma(228))
    content((-0.12, Y(v)), anchor: "east", tiny[#calc.round(v)])
  }
  line((0, 0), (X(10.0) + 0.3, 0), stroke: 0.9pt + ink, mark: arrow(ink))
  line((0, 0), (0, Y(40.0) + 0.3), stroke: 0.9pt + ink, mark: arrow(ink))
  content((X(0.3), -0.5), anchor: "north", small[算术强度（乘加每字节，对数坐标）])
  content((-0.55, Y(40.0) + 0.3), anchor: "south-west", small[乘加每周期])

  // 两根屋顶
  line((X(0.01), Y(0.32)), (X(1.0 / 3.0), Y(32.0 / 3.0)), stroke: 1.1pt + warn)
  line((X(1.0 / 3.0), Y(32.0 / 3.0)), (X(10.0), Y(32.0 / 3.0)), stroke: 1.1pt + accent)
  content((X(0.09), Y(0.72)), anchor: "west", text(fill: warn, tiny[访存端口：每拍一个 32 字节事务]))
  content((X(0.42), Y(11.6)), anchor: "south-west", text(fill: accent, tiny[发射带宽：每 32 次乘加要发 3 条指令]))
  line((X(0.01), Y(32.0)), (X(10.0), Y(32.0)), stroke: (paint: ink, thickness: 0.8pt,
    dash: "dashed"))
  content((X(0.012), Y(27.0)), anchor: "north-west", tiny[一条指令 32 条通道的理论峰值])

  // 四个实测点
  let pt(ai, rate, name, dy, anchor) = {
    circle((X(ai), Y(rate)), radius: 0.085, fill: ink, stroke: none)
    content((X(ai), Y(rate) + dy), anchor: anchor, tiny(name))
  }
  pt(0.030, 0.963, [朴素 0.96], 0.18, "south-west")
  pt(0.199, 6.36, [合并访存 6.36], 0.16, "south-east")
  pt(3.556, 9.64, [分块 9.64], 0.0, "east")
  pt(3.556, 7.88, [有存储体冲突 7.88], -0.18, "north-east")
})
