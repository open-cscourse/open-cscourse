// 屋顶线：换上矩阵乘累加指令之后，算力那条屋顶从每周期 10.67 次乘加抬到 1024 次，
// 拐点也从 0.33 个乘加每字节右移到 32，5.3.2 那个“算术强度已经够了”的分块就不够了。
// 五个点的坐标全部由本小节与 5.3.2 的 code/ 下的模型机测得。
#import "common.typ": *
#show: base
#let X(v) = (calc.log(v) + 2.0) / 4.0 * 9.0
#let Y(v) = (calc.log(v) + 0.5) / 4.0 * 5.6
#canvas(length: 1cm, {
  import draw: *
  for e in (-2, -1, 0, 1, 2) {
    let v = calc.pow(10.0, e)
    line((X(v), 0), (X(v), Y(2000.0)), stroke: 0.3pt + luma(230))
    content((X(v), -0.15), anchor: "north",
      tiny[#if e < 0 { [0.#("0" * (-e - 1))1] } else { [#calc.pow(10, e)] }])
  }
  for v in (1.0, 10.0, 100.0, 1000.0) {
    line((0, Y(v)), (X(100.0), Y(v)), stroke: 0.3pt + luma(230))
    content((-0.12, Y(v)), anchor: "east", tiny[#calc.round(v)])
  }
  line((0, 0), (X(100.0) + 0.3, 0), stroke: 0.9pt + ink, mark: arrow(ink))
  line((0, 0), (0, Y(2000.0) + 0.3), stroke: 0.9pt + ink, mark: arrow(ink))
  content((X(0.3), -0.52), anchor: "north", small[算术强度（乘加每字节，对数坐标）])
  content((-0.5, Y(2000.0) + 0.3), anchor: "south-west", small[乘加每周期（对数坐标）])

  // 访存端口那条斜线：每拍一个 32 字节事务
  line((X(0.01), Y(0.32)), (X(32.0), Y(1024.0)), stroke: 1.1pt + warn)
  content((X(0.055), Y(2.6)), anchor: "west", text(fill: warn, tiny[访存端口：每拍一个 32 字节事务]))
  // 两根算力屋顶
  line((X(1.0 / 3.0), Y(10.67)), (X(100.0), Y(10.67)),
    stroke: (paint: luma(120), thickness: 0.9pt, dash: "dashed"))
  content((X(0.4), Y(10.67)), anchor: "south-west", text(fill: luma(100),
    tiny[5.3.2 的发射带宽上限 10.67]))
  line((X(32.0), Y(1024.0)), (X(100.0), Y(1024.0)), stroke: 1.2pt + accent)
  content((X(1.1), Y(1024.0)), anchor: "south-west", text(fill: accent,
    tiny[张量单元：每拍 1024 次乘加，拐点在 32 个乘加每字节]))
  line((X(3.556), Y(0.4)), (X(3.556), Y(1300.0)),
    stroke: (paint: accent.lighten(55%), thickness: 0.6pt, dash: "dotted"))
  content((X(3.7), Y(0.55)), anchor: "west", text(fill: accent, tiny[本小节的分块：3.556]))

  let pt(ai, rate, name, dx, dy, anchor) = {
    circle((X(ai), Y(rate)), radius: 0.085, fill: ink, stroke: none)
    content((X(ai) + dx, Y(rate) + dy), anchor: anchor, tiny(name))
  }
  pt(0.030, 0.96, [朴素 0.96], 0.1, 0.0, "west")
  pt(0.199, 6.36, [合并访存 6.36], 0.1, 0.05, "west")
  pt(3.556, 9.64, [5.3.2 分块 9.64], -0.12, -0.1, "north-east")
  pt(3.556, 58.7, [矩阵乘累加指令 58.7], -0.12, 0.0, "east")
  pt(3.556, 93.4, [片段装载指令 93.4], 0.14, 0.08, "west")
})
