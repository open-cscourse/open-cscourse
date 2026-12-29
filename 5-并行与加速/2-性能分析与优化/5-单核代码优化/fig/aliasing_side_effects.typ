// 5.2.5 指针别名与跨边界函数调用迫使编译器每步重读内存的优化阻断。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上框: 保守优化阻断
  rect((0, 4.10), (17.80, 7.50), radius: 0.14, fill: bad.lighten(95%), stroke: 0.85pt + bad)
  content((8.90, 7.05), anchor: "center", small(text(fill: bad)[保守语义假设阻断寄存器提升与向量化（CPE 18.00 至 10.00）]))

  boxnode(draw, (0.34, 4.50), (4.34, 6.40),
    tiny[跨单元调用 `vec_length`\ 副作用未知，每步重调], bg: white, c: bad)
  boxnode(draw, (4.76, 4.50), (8.76, 6.40),
    tiny[潜在重叠 `dest = &a[1]`\ 重读 `*dest` 等转发 6 拍], bg: bad.lighten(86%), c: bad)
  boxnode(draw, (9.18, 4.50), (13.18, 6.40),
    tiny[标量乘加 `vfmadd231sd`\ 算术流水延迟 4 拍], bg: white, c: bad)
  boxnode(draw, (13.60, 4.50), (17.46, 6.40),
    tiny[每轮写回内存 `*dest`\ 仅 0.33 至 0.60 GFLOP/s], bg: white, c: bad)

  line((4.34, 5.45), (4.76, 5.45), stroke: 0.85pt + bad, mark: arrow(bad))
  line((8.76, 5.45), (9.18, 5.45), stroke: 0.85pt + bad, mark: arrow(bad))
  line((13.18, 5.45), (13.60, 5.45), stroke: 0.85pt + bad, mark: arrow(bad))

  // 下框: 显式语义契约解除阻断
  rect((0, 0.20), (17.80, 3.60), radius: 0.14, fill: okcol.lighten(95%), stroke: 0.85pt + okcol)
  content((8.90, 3.15), anchor: "center", small(text(fill: okcol)[显式纯度与无别名契约实现寄存器提升（CPE 降至 4.00）]))

  boxnode(draw, (0.34, 0.60), (4.34, 2.50),
    tiny[入口外提边界 `n` 或 `-flto`\ 循环内零函数调用], bg: white, c: okcol)
  boxnode(draw, (4.76, 0.60), (8.76, 2.50),
    tiny[局部变量 `acc` 或 `restrict`\ 证明与 `a[i]` 无重叠], bg: white, c: okcol)
  boxnode(draw, (9.18, 0.60), (13.18, 2.50),
    tiny[常驻寄存器 `%xmm0` 累加\ 消除存储转发停顿], bg: okcol.lighten(86%), c: okcol)
  boxnode(draw, (13.60, 0.60), (17.46, 2.50),
    tiny[退出后单次写回 `*dest`\ 达延迟界 1.50 GFLOP/s], bg: white, c: okcol)

  line((4.34, 1.55), (4.76, 1.55), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((8.76, 1.55), (9.18, 1.55), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((13.18, 1.55), (13.60, 1.55), stroke: 0.85pt + okcol, mark: arrow(okcol))
})
