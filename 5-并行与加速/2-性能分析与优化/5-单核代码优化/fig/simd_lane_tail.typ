// 5.2.5 宽度对齐的 SIMD 宽向量车道打包运算与尾部残余标量收尾。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 顶部对齐数组
  rect((0, 4.75), (17.20, 7.35), radius: 0.14, fill: grey.lighten(55%), stroke: 0.85pt + ink)
  content((8.60, 6.92), anchor: "center", small[64 B 缓存行对齐输入数组 `a[0..n-1]` 的向量分块与尾部剥离])

  for i in range(8) {
    let x0 = 0.38 + i * 1.45
    boxnode(draw, (x0, 5.15), (x0 + 1.35, 6.32),
      tiny[车道 #str(i)\ `a[8m+`#str(i)`]`], bg: accent.lighten(88%), c: accent)
  }
  for r in range(3) {
    let x0 = 12.42 + r * 1.48
    boxnode(draw, (x0, 5.15), (x0 + 1.38, 6.32),
      tiny[余数 #str(r)\ 尾部标量], bg: gold.lighten(88%), c: gold)
  }

  // 下部三条执行与归约路径
  boxnode(draw, (0.38, 2.05), (5.92, 4.05),
    tiny[八车道打包乘加 `vfmadd231pd`\ 八路 `vacc0..7` 并发更新], bg: accent.lighten(92%), c: accent)

  boxnode(draw, (6.42, 2.05), (11.92, 4.05),
    tiny[循环外向量二分折叠与水平求和\ `vacc0..7` 折为单向量再跨道相加], bg: okcol.lighten(92%), c: okcol)

  boxnode(draw, (12.42, 2.05), (16.80, 4.05),
    tiny[标量或掩码收尾循环\ 处理不足 8 元素余数], bg: gold.lighten(92%), c: gold)

  boxnode(draw, (4.20, 0.25), (14.14, 1.35),
    tiny[汇总输出标量归约值 `*dest`（主循环达 96.0 GFLOP/s）], bg: white, c: okcol)

  line((6.00, 5.15), (3.15, 4.05), stroke: 0.85pt + accent, mark: arrow(accent))
  line((14.60, 5.15), (14.60, 4.05), stroke: 0.85pt + gold, mark: arrow(gold))
  line((5.92, 3.05), (6.42, 3.05), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((9.17, 2.05), (9.17, 1.35), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((14.60, 2.05), (12.60, 1.35), stroke: 0.85pt + gold, mark: arrow(gold))
})
