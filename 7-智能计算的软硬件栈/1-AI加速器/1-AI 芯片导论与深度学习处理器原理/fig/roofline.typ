// 一台 16×16 阵列、每周期 256 次乘加、片外带宽 16 字节每周期的加速器的 Roofline，
// 以及同一个卷积层在几种映射下的算术强度。数据来自 ../code 的第 0、2、3、5 步。
#import "common.typ": *
#show: base
#let peak = 256.0
#let bw = 16.0
#canvas(length: 1cm, {
  import draw: *
  let X(i) = (calc.log(i, base: 2) + 4) * 0.95          // 横轴：算术强度，2 的幂
  let Y(p) = calc.log(p, base: 2) * 0.72                // 纵轴：每周期的乘加次数
  for e in range(-4, 7) {
    line((X(calc.pow(2.0, e)), 0), (X(calc.pow(2.0, e)), Y(peak) + 0.3), stroke: 0.3pt + luma(222))
  }
  for e in range(0, 9) {
    line((0, Y(calc.pow(2.0, e))), (X(64.0), Y(calc.pow(2.0, e))), stroke: 0.3pt + luma(222))
  }
  line((0, 0), (X(64.0) + 0.3, 0), stroke: 0.9pt + ink, mark: arrow(ink))
  line((0, 0), (0, Y(peak) + 0.5), stroke: 0.9pt + ink, mark: arrow(ink))
  for (i, t) in ((0.0625, [1/16]), (0.25, [1/4]), (1.0, [1]), (4.0, [4]), (16.0, [16]), (64.0, [64])) {
    line((X(i), 0), (X(i), -0.12), stroke: 0.8pt + ink)
    content((X(i), -0.26), small(t), anchor: "north")
  }
  for p in (1.0, 4.0, 16.0, 64.0, 256.0) {
    line((0, Y(p)), (-0.12, Y(p)), stroke: 0.8pt + ink)
    content((-0.22, Y(p)), small[#calc.round(p)], anchor: "east")
  }
  content((X(1.0), -0.72), small[算术强度（每字节的乘加次数）], anchor: "north")
  content((-1.0, Y(peak) + 0.5), small[每周期的乘加次数], anchor: "south")
  // Roofline：斜线段受片外带宽限制，水平段受运算单元数限制
  line((X(0.0625), Y(0.0625 * bw)), (X(peak / bw), Y(peak)), stroke: 1.6pt + accent)
  line((X(peak / bw), Y(peak)), (X(64.0), Y(peak)), stroke: 1.6pt + accent)
  line((X(peak / bw), 0), (X(peak / bw), Y(peak)),
    stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"))
  content((X(15.0), Y(1.3)), anchor: "east", text(size: 6.5pt, fill: warn)[
    平衡点 16，强度低于它的算子受带宽限制])
  content((X(45.0), Y(peak) + 0.16), anchor: "south", text(size: 6.5pt, fill: accent)[峰值 256])
  content((X(6.0), Y(80)), anchor: "west", text(size: 6.5pt, fill: accent)[斜率就是片外带宽])
  // 几种映射测得的算术强度，编号与左上角的清单对应
  let pts = (
    (1, 0.125, [每次乘加都从片外取两个操作数]),
    (2, 1.042, [整个输入通道维度留在最内层]),
    (3, 8.372, [按输出通道与输出位置分块]),
    (4, 14.17, [输出驻留的分块映射]),
    (5, 18.09, [输出驻留，一块含全部输入通道]),
    (6, 28.6, [三个张量各搬一遍的下界]),
  )
  for (k, i, _) in pts {
    let p = calc.min(peak, i * bw)
    circle((X(i), Y(p)), radius: 0.17, fill: white, stroke: 1pt + ink)
    content((X(i), Y(p)), text(size: 6pt)[#k])
  }
  for (k, i, t) in pts {
    let y = Y(peak) + 0.1 - (k - 1) * 0.37
    circle((X(0.075), y), radius: 0.17, fill: white, stroke: 1pt + ink)
    content((X(0.075), y), text(size: 6pt)[#k])
    content((X(0.075) + 0.3, y), anchor: "west", small[#t（#calc.round(i, digits: 2)）])
  }
})
