// 第 4 步：代价模型算出的三种算法耗时，64 个进程，双对数坐标。
// α 取 1.2 微秒、带宽取 2.2 GB/s，都是本机由 ../code/r4.c 的乒乓测量得到的值。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let a = 1.2e-6
  let b = 1.0 / 2.2e9
  let np = 64
  let lg = 6
  let tn(k) = 2.0 * (np - 1) * (a + k * b) * 1e6
  let tt(k) = 2.0 * lg * (a + k * b) * 1e6
  let tr(k) = (2.0 * (np - 1) * a + 2.0 * (np - 1) / np * k * b) * 1e6
  let X(e) = (e - 10.0) / 16.0 * 7.6
  let Y(t) = (calc.log(t) - 1.0) / 5.6 * 4.4
  // 坐标轴
  line((0, 0), (7.8, 0), stroke: 0.5pt + ink)
  line((0, 0), (0, 4.6), stroke: 0.5pt + ink)
  for (e, lab) in ((10, [1 KiB]), (15, [32 KiB]), (20, [1 MiB]), (25, [32 MiB])) {
    line((X(e), 0), (X(e), -0.08), stroke: 0.4pt + ink)
    content((X(e), -0.14), anchor: "north", tiny(lab))
  }
  for (p, lab) in ((2, [100 µs]), (3, [1 ms]), (4, [10 ms]), (5, [100 ms]), (6, [1 s])) {
    line((0, Y(calc.pow(10.0, p))), (-0.08, Y(calc.pow(10.0, p))), stroke: 0.4pt + ink)
    content((-0.14, Y(calc.pow(10.0, p))), anchor: "east", tiny(lab))
  }
  // 三条曲线
  let curve(f, c, w) = {
    let pts = ()
    let i = 0
    while i <= 32 {
      let e = 10.0 + i * 0.5
      pts.push((X(e), Y(f(calc.pow(2.0, e)))))
      i += 1
    }
    line(..pts, stroke: w + c)
  }
  curve(tn, warn, 1.0pt)
  curve(tt, ink, 1.0pt)
  curve(tr, accent, 1.4pt)
  content((X(23.0), Y(tn(calc.pow(2.0, 23.0))) + 0.2), anchor: "south-east",
    tiny(text(fill: warn)[集中式 2(N−1)(α+Kβ)]))
  content((X(24.5), Y(tt(calc.pow(2.0, 24.5))) + 0.18), anchor: "south-east",
    tiny[树形 2log₂N(α+Kβ)])
  content((X(25.0), Y(tr(calc.pow(2.0, 25.0))) - 0.14), anchor: "north-east",
    tiny(text(fill: accent)[环形 2(N−1)α+2(N−1)Kβ/N]))
  // 交叉点
  let kc = 30002.0
  let ec = calc.log(kc) / calc.log(2.0)
  circle((X(ec), Y(tt(kc))), radius: 0.07, fill: accent, stroke: none)
  line((X(ec), Y(tt(kc))), (X(ec) - 0.5, Y(tt(kc)) + 1.0), stroke: 0.4pt + accent)
  content((X(ec) - 0.55, Y(tt(kc)) + 1.05), anchor: "south-east", tiny(text(fill: accent)[交叉点 30 KB]))
  content((-1.1, -0.65), anchor: "north-west", note(9.6cm)[横轴是一次全归约的数据量，纵轴是模型算出的耗时，双对数坐标。小消息那一端三条线都压在各自的延迟项上，树形的 2log₂N 个延迟远少于另外两种的 2(N−1) 个；大消息那一端带宽项主导，环形每个进程只搬 2(N−1)K/N 而树形要搬 2log₂N 份。交叉点在 30 KB 上下，由 K\* = α(N−1−log₂N) / (β(log₂N−(N−1)/N)) 给出。])
})
