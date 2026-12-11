// Roofline。stage 0：一台 16×16 阵列、每周期 256 次乘加、片外带宽 16 字节每周期的机器，
// 以及同一个卷积层在几种映射下的算术强度。stage 1：三台机器的 Roofline 与各自的平衡点。
#import "common.typ": *
#show: base
#let stage = int(sys.inputs.at("stage", default: "0"))
#canvas(length: 1cm, {
  import draw: *
  if stage == 0 {
    let peak = 256.0
    let bw = 16.0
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
    let pts = (
      (1, 0.125, [每次乘加都从片外取两个操作数]),
      (2, 1.042, [只换循环次序，不分块]),
      (3, 8.372, [按输出通道与输出位置分块]),
      (4, 18.09, [输出驻留，一块含全部输入通道]),
      (5, 28.6, [三个张量各搬一遍的下界]),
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
  } else {
    let X(i) = (calc.log(i, base: 2) + 3) * 0.58
    let Y(p) = calc.log(p, base: 2) * 0.38
    let top = Y(65536.0)
    // 六个真实模型的算术强度落在这一带，先画底色，免得盖住后面的线
    rect((X(64.0), 0.02), (X(2888.0), top), fill: accent.lighten(94%), stroke: none)
    for e in range(-3, 13) {
      line((X(calc.pow(2.0, e)), 0), (X(calc.pow(2.0, e)), top + 0.3), stroke: 0.3pt + luma(228))
    }
    for e in range(0, 17, step: 2) {
      line((0, Y(calc.pow(2.0, e))), (X(4096.0), Y(calc.pow(2.0, e))), stroke: 0.3pt + luma(228))
    }
    line((0, 0), (X(4096.0) + 0.3, 0), stroke: 0.9pt + ink, mark: arrow(ink))
    line((0, 0), (0, top + 0.5), stroke: 0.9pt + ink, mark: arrow(ink))
    for i in (0.125, 1.0, 16.0, 256.0, 4096.0) {
      line((X(i), 0), (X(i), -0.12), stroke: 0.8pt + ink)
      content((X(i), -0.26), small[#(if i < 1.0 { [1/8] } else { [#calc.round(i)] })], anchor: "north")
    }
    for p in (1.0, 16.0, 256.0, 4096.0, 65536.0) {
      line((0, Y(p)), (-0.12, Y(p)), stroke: 0.8pt + ink)
      content((-0.22, Y(p)), small[#calc.round(p)], anchor: "east")
    }
    content((X(16.0), -0.72), small[算术强度（每字节的乘加次数）], anchor: "north")
    content((-1.1, top + 0.5), small[每周期的乘加次数], anchor: "south")
    content((X(430.0), Y(1.3)), anchor: "south", text(size: 6pt, fill: accent)[
      六个真实模型的强度落在这一带])
    // 三台机器：峰值、带宽、线型、颜色、名字
    let machines = (
      (256.0, 16.0, none, accent, [16×16 阵列，每周期 16 字节]),
      (65536.0, 16.0, "dashed", warn, [阵列放大到 256×256，带宽不变]),
      (65536.0, 48.0, "dotted", luma(80), [256×256 阵列，带宽加到三倍]),
    )
    for (k, (peak, bw, dash, col, name)) in machines.enumerate() {
      let b = peak / bw
      line((X(0.125), Y(0.125 * bw)), (X(b), Y(peak)), stroke: (paint: col, thickness: 1.3pt, dash: dash))
      line((X(b), Y(peak)), (X(4096.0), Y(peak)), stroke: (paint: col, thickness: 1.3pt, dash: dash))
      circle((X(b), Y(peak)), radius: 0.08, fill: col, stroke: none)
      content((X(0.3), -1.3 - k * 0.4), anchor: "west", text(size: 6pt, col)[
        #name，平衡点 #calc.round(b)])
      line((X(0.125), -1.3 - k * 0.4), (X(0.28), -1.3 - k * 0.4),
        stroke: (paint: col, thickness: 1.3pt, dash: dash))
    }
    circle((X(200.0), Y(200.0 * 48.0)), radius: 0.09, fill: warn, stroke: none)
    line((X(500.0), Y(70.0)), (X(215.0), Y(200.0 * 48.0) - 0.08), stroke: 0.5pt + warn)
    content((X(520.0), Y(70.0)), anchor: "west", text(size: 6pt, fill: warn)[
      时延上限把批量压到 200，\
      强度也就是 200，只用到峰值的 15%])
  }
})
