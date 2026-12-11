// 第 2 步：一条矩阵指令的利用率随流式长度与阵列边长的变化。实心点是 ../code/d2.c 测得的，
// 曲线是同一个式子 L/(L+3n+2) 的延伸，其中 n 拍装载权重、2n−2 拍填充与排空、4 拍循环控制。
#import "common.typ": *
#show: base
#let X(l) = (calc.log(l, base: 2) - 2) * 0.78
#let Y(u) = u * 4.6
#canvas(length: 1cm, {
  import draw: *
  // 坐标轴
  for u in (0.0, 0.2, 0.4, 0.6, 0.8, 1.0) {
    line((0, Y(u)), (X(16384.0), Y(u)), stroke: 0.3pt + luma(225))
    content((-0.15, Y(u)), anchor: "east", text(size: 6pt)[#calc.round(u * 100) %])
  }
  for l in (4, 16, 64, 256, 1024, 4096, 16384) {
    line((X(l * 1.0), 0), (X(l * 1.0), -0.12), stroke: 0.7pt + ink)
    content((X(l * 1.0), -0.22), anchor: "north", text(size: 6pt)[#l])
  }
  line((0, 0), (X(16384.0) + 0.3, 0), stroke: 0.9pt + ink, mark: arrow(ink))
  line((0, 0), (0, Y(1.0) + 0.4), stroke: 0.9pt + ink, mark: arrow(ink))
  content((X(256.0), -0.55), anchor: "north", small[一条矩阵指令流过阵列的输入向量个数 L（对数坐标）])
  content((-0.9, Y(1.0) + 0.4), anchor: "south", small[运算单元利用率])
  // 利用率曲线
  let util(l, n) = l / (l + 3 * n + 2)
  let curve(n, col, dashed) = {
    let pts = ()
    for i in range(0, 61) {
      let l = calc.pow(2.0, 2 + i * 0.2)
      pts.push((X(l), Y(util(l, n))))
    }
    line(..pts, stroke: (paint: col, thickness: 1.2pt,
      dash: if dashed { "dashed" } else { none }))
  }
  curve(4, accent.lighten(40%), false)
  curve(8, accent.lighten(20%), false)
  curve(16, accent, false)
  curve(128, ink, true)
  curve(256, warn, true)
  // 测得的点
  for (n, col) in ((4, accent.lighten(40%)), (8, accent.lighten(20%)), (16, accent)) {
    for l in (4, 16, 49, 196, 784) {
      circle((X(l * 1.0), Y(util(l * 1.0, n))), radius: 0.08, fill: col, stroke: none)
    }
  }
  // 图例
  let legend = ((4, accent.lighten(40%), false, [阵列边长 4]), (8, accent.lighten(20%), false, [8]),
    (16, accent, false, [16，模拟器测到这里]),
    (128, ink, true, [128，按同一个式子延伸]), (256, warn, true, [256，TPU v1 的阵列边长]))
  for (i, (n, col, dashed, name)) in legend.enumerate() {
    let y = Y(0.98) - i * 0.34
    line((0.3, y), (1.0, y), stroke: (paint: col, thickness: 1.2pt,
      dash: if dashed { "dashed" } else { none }))
    content((1.15, y), anchor: "west", text(size: 6pt, name))
  }
  // 这个卷积层能给出的最长流式长度
  line((X(784.0), 0), (X(784.0), Y(1.0) + 0.1),
    stroke: (paint: luma(120), thickness: 0.7pt, dash: "dashed"))
  content((X(784.0) + 0.1, Y(1.0) + 0.1), anchor: "south-west", text(size: 6pt)[
    整张 28×28 输出特征图\ 只有 784 个位置])
  content((0.1, -1.3), anchor: "north-west", small[
    阵列边长翻倍，填充与排空的拍数也翻倍，要维持同样的利用率，流式长度就得跟着翻倍。])
})
