// 5.2.5 从消除循环低效到多路累加与 SIMD 向量化的每元素周期数 CPE 跌落阶梯。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0.10), (16.80, 7.60), radius: 0.14, fill: grey.lighten(55%), stroke: 0.85pt + ink)
  content((8.40, 7.12), anchor: "center", small[3.0 GHz 基准核双精度归约六阶 CPE 跌落阶梯（$T(n) = T_0 + c dot n$）])

  let stages = (
    ([1. 循环内跨单元函数调用], 6.40, bad, [18.00 拍（0.33 GFLOP/s）]),
    ([2. 外提调用仍存指针别名], 4.40, gold, [10.00 拍（0.60 GFLOP/s）]),
    ([3. 局部累加器消除别名], 2.20, accent, [4.00 拍（1.50 GFLOP/s）]),
    ([4. 单累加器 8x1 循环展开], 2.20, accent, [4.00 拍（浮点非结合律）]),
    ([5. 八路标量独立累加器], 0.56, purple, [0.50 拍（12.0 GFLOP/s）]),
    ([6. 八路向量配八累加器], 0.18, okcol, [0.0625 拍（96.0 GFLOP/s）]),
  )

  for (idx, item) in stages.enumerate() {
    let (lbl, barw, col, val) = item
    let yc = 6.10 - idx * 0.90
    content((0.46, yc), anchor: "west", tiny[#lbl])
    rect((5.30, yc - 0.22), (5.30 + barw, yc + 0.22), radius: 0.06, fill: col.lighten(25%), stroke: 0.7pt + col)
    content((5.30 + barw + 0.24, yc), anchor: "west", tiny(text(fill: col)[#val]))
  }

  content((8.40, 0.56), anchor: "center",
    tiny[硬件理论双界：标量延迟界 4.00 拍，标量吞吐界 0.50 拍，八路向量吞吐界 0.0625 拍])
})
