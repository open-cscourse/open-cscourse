// 5.2.5 单累加器跨迭代数据依赖长链对比多路独立累加器重结合并发链。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左半图: 4x1 串行依赖长链
  rect((0, 0.15), (6.30, 7.60), radius: 0.14, fill: bad.lighten(95%), stroke: 0.85pt + bad)
  content((3.15, 7.12), anchor: "center", small(text(fill: bad)[4x1 单累加器串行依赖链]))
  content((3.15, 6.62), anchor: "center", tiny[写后读串联，4 元素耗时 16 拍])

  boxnode(draw, (1.55, 5.65), (4.75, 6.25), tiny[`acc` 上轮输出], bg: white, c: bad)
  for i in range(4) {
    let y0 = 4.50 - i * 1.05
    boxnode(draw, (0.48, y0), (5.82, y0 + 0.68),
      tiny[乘加 `a[i+`#str(i)`]`（4 拍）], bg: bad.lighten(86%), c: bad)
    let y_prev = if i == 0 { 5.65 } else { 4.50 - (i - 1) * 1.05 }
    line((3.15, y_prev), (3.15, y0 + 0.68), stroke: 0.85pt + bad, mark: arrow(bad))
  }
  content((3.15, 0.56), anchor: "center", tiny(text(fill: bad)[受非结合律制约，CPE = 4.00]))

  // 右半图: 4x4 多路独立累加并发链
  rect((6.75, 0.15), (17.20, 7.60), radius: 0.14, fill: okcol.lighten(95%), stroke: 0.85pt + okcol)
  content((11.98, 7.12), anchor: "center", small(text(fill: okcol)[4x4 多路独立累加器并发链]))
  content((11.98, 6.62), anchor: "center", tiny[拆解为四条无依赖链，双流水线并发投送，4 元素缩至 4 拍])

  for j in range(4) {
    let x0 = 7.15 + j * 2.48
    let xc = x0 + 1.08
    boxnode(draw, (x0, 5.20), (x0 + 2.16, 5.95), tiny[`acc`#str(j)], bg: white, c: okcol)
    boxnode(draw, (x0, 3.35), (x0 + 2.16, 4.48),
      tiny[独立乘加链 #str(j)\ 延迟 4 拍], bg: okcol.lighten(84%), c: okcol)
    line((xc, 5.20), (xc, 4.48), stroke: 0.85pt + okcol, mark: arrow(okcol))
    line((xc, 3.35), (11.98, 2.42), stroke: (paint: okcol, thickness: 0.75pt, dash: "dashed"), mark: arrow(okcol))
  }

  boxnode(draw, (7.60, 1.12), (16.36, 2.42),
    tiny[循环尾声单次树状合并\ `(acc0 + acc1) + (acc2 + acc3)`], bg: white, c: okcol)
  content((11.98, 0.56), anchor: "center",
    tiny(text(fill: okcol)[利特尔定律 $k = L times R = 8$ 路饱和双单元，标量 CPE = 0.50]))
})
