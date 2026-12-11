// 第 2 步：三台机器的 Roofline 与实测点。横轴是算术强度，纵轴是每周期完成的乘加次数，
// 两轴都是对数。实心点由 ../code/t0.c 与 ../code/t2.c 测得。平衡点 1350 与换成 GDDR5
// 之后的 250 取自 Jouppi 等，ISCA 2017 的第 4 节与第 7 节；115 由谷歌云 TPU 系统架构
// 文档给出的 v4 参数（每片 275 TFLOPS、HBM 带宽 1200 GB/s）折算而来。
#import "common.typ": *
#show: base
#let X(i) = calc.log(i, base: 10) * 1.75
#let Y(p) = calc.log(p, base: 10) * 1.15
#canvas(length: 1cm, {
  import draw: *
  for p in (1, 10, 100, 1000, 10000, 65536) {
    line((0, Y(p)), (X(10000.0), Y(p)), stroke: 0.3pt + luma(228))
    content((-0.12, Y(p)), anchor: "east", text(size: 6pt)[#p])
  }
  for i in (1, 10, 100, 1000, 10000) {
    line((X(i * 1.0), 0), (X(i * 1.0), -0.12), stroke: 0.7pt + ink)
    content((X(i * 1.0), -0.22), anchor: "north", text(size: 6pt)[#i])
  }
  line((0, 0), (X(10000.0) + 0.3, 0), stroke: 0.9pt + ink, mark: arrow(ink))
  line((0, 0), (0, Y(65536.0) + 0.3), stroke: 0.9pt + ink, mark: arrow(ink))
  content((X(100.0), -0.5), anchor: "north", small[算术强度（每字节的乘加次数）])
  content((-0.75, Y(65536.0) + 0.35), anchor: "south-west", small[每周期乘加次数])
  // 三条 Roofline
  let roof(peak, b, col, dash) = {
    let knee = peak / b
    line((X(1.0), Y(b)), (X(knee), Y(peak)), (X(10000.0), Y(peak)),
      stroke: (paint: col, thickness: 1.1pt, dash: dash))
    circle((X(knee), Y(peak)), radius: 0.06, fill: col, stroke: none)
  }
  roof(65536.0, 48.0, accent, none)
  roof(65536.0, 16.0, luma(130), "dashed")
  roof(256.0, 16.0, warn, "dashed")
  content((X(1.1), Y(30000.0)), anchor: "west", text(size: 6pt, fill: accent)[
    256×256 阵列，48 字节每周期])
  content((X(1100.0), Y(2200.0)), anchor: "west", text(size: 6pt, fill: luma(110))[
    256×256 阵列\ 16 字节每周期])
  content((X(1.1), Y(4.0)), anchor: "west", text(size: 6pt, fill: warn)[
    16×16 阵列，16 字节每周期])
  // 形状决定的那道更低的天花板
  line((X(1.0), Y(1024.0)), (X(10000.0), Y(1024.0)),
    stroke: (paint: warn, thickness: 0.9pt, dash: "dotted"))
  content((X(1.3), Y(1024.0) + 0.1), anchor: "south-west",
    box(fill: white, inset: (x: 1pt, y: 0.5pt), text(size: 6pt, fill: warn)[
      这个层只用得上 32×32 个单元]))
  // 实测点，编号见下面的说明
  let pts = ((18.09, 121.51), (18.09, 194.21), (28.62, 274.12), (28.62, 419.96),
    (196.0, 572.76), (392.0, 706.46))
  for (k, (i, p)) in pts.enumerate() {
    circle((X(i), Y(p)), radius: 0.09, fill: ink, stroke: none)
    content((X(i), Y(p)), text(size: 5pt, fill: white)[#(k + 1)])
  }
  content((0.0, -0.85), anchor: "north-west", small[
    六个实测点分别是，1 放大到 256×256，每周期 121 次乘加；2 原来的 16×16 机器，194 次；\
    3 换成统一缓冲区，274 次；4 带宽换到 48 字节每周期，420 次；5 激活值留在片上，573 次；\
    6 再把批量开到 2，706 次。带宽翻一倍，平衡点就往左移一倍。])
})
