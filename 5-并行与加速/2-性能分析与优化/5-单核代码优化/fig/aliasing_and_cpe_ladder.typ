// 5.2.5 内存别名重叠机理与单核归约循环六阶 CPE 演进对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左半图 x in [0, 6.56]: 内存别名 vs 寄存器提升
  rect((0, 3.32), (6.56, 6.24), radius: 0.12, fill: warn.lighten(94%), stroke: 0.85pt + warn)
  content((3.28, 5.96), anchor: "center", small(text(fill: warn)[*潜在内存别名迫使每步往返读写内存*]))
  content((3.28, 5.58), anchor: "center", tiny[若 `dest` 指向 `a[1]`，写 `*dest` 会覆盖后续要读的 `a[1]`])

  for i in range(4) {
    let x0 = 0.28 + i * 1.52
    let is_ov = (i == 1)
    unit(draw, (x0, 4.76), (x0 + 1.44, 5.28),
      tiny[#if is_ov [*`a[1]` 重叠*] else [`a[`#str(i)`]`]],
      bg: if is_ov { warn.lighten(82%) } else { white },
      c: if is_ov { warn } else { ink }, w: 0.75pt)
  }

  unit(draw, (0.28, 3.52), (2.18, 4.42), tiny[读 `*dest` 与 `a`\ 存储转发等待], bg: white, c: warn)
  unit(draw, (2.42, 3.52), (4.14, 4.42), tiny[标量 `FMA`\ 延迟 $4$ 周期], bg: white, c: warn)
  unit(draw, (4.42, 3.52), (6.28, 4.42), tiny[写回 `*dest`\ 共 `10.0` 周期], bg: white, c: warn)
  line((2.14, 3.97), (2.42, 3.97), stroke: 0.8pt + warn, mark: arrow(warn))
  line((4.14, 3.97), (4.42, 3.97), stroke: 0.8pt + warn, mark: arrow(warn))

  // 左下框: restrict 或局部累加器
  rect((0, 0.04), (6.56, 3.08), radius: 0.12, fill: okcol.lighten(94%), stroke: 0.85pt + okcol)
  content((3.28, 2.80), anchor: "center", small(text(fill: okcol)[*局部标量累加器或 `restrict` 无别名契约*]))
  content((3.28, 2.42), anchor: "center", tiny[确认指针无重叠后，编译器将累加变量提升至寄存器])

  unit(draw, (0.28, 1.32), (2.14, 2.14), tiny[流式只读 `a[i]`\ 零转发停顿], bg: white, c: okcol)
  unit(draw, (2.42, 1.32), (4.24, 2.14), tiny[寄存器 `%xmm0`\ 累加环 $4$ 周期], bg: okcol.lighten(84%), c: okcol)
  unit(draw, (4.52, 1.32), (6.28, 2.14), tiny[循环退出后\ 单次写 `*dest`], bg: white, c: okcol)
  line((2.14, 1.73), (2.42, 1.73), stroke: 0.8pt + okcol, mark: arrow(okcol))
  line((4.24, 1.73), (4.52, 1.73), stroke: 0.8pt + okcol, mark: arrow(okcol))
  content((3.28, 0.68), anchor: "center",
    align(center, tiny[`CPE` 从 `10.00` 降至 `4.00`\ 触及标量功能单元延迟界 `1.50 GFLOP/s`]))

  // 右半图 x in [6.88, 14.04]: 单核六阶 CPE 与 GFLOP/s 阶梯对比
  rect((6.88, 0.10), (14.04, 6.24), radius: 0.12, fill: grey.lighten(45%), stroke: 0.85pt + ink)
  content((10.46, 5.94), anchor: "center", small[*单核归约循环六阶 `CPE` 演进（3.0 GHz 基准核）*])
  content((10.46, 5.54), anchor: "center", tiny[由 $T(n) = T_0 + c dot n$ 剥离启动开销 $T_0$，提取斜率 $c$（周期每元素）])

  let stages = (
    ([1. 边界函数调用未外提], 3.24, warn, [`CPE = 18.00`（`0.33 G/s`）]),
    ([2. 外提调用仍存内存别名], 2.50, gold, [`CPE = 10.00`（`0.60 G/s`）]),
    ([3. 局部累加器消除别名], 1.48, accent, [`CPE = 4.00`（`1.50 G/s`）]),
    ([4. 单累加器 `8x1` 展开], 1.48, accent, [`CPE = 4.00`（非结合律）]),
    ([5. 多累加器 `8x8` 并行], 0.50, purple, [`CPE = 0.50`（`12.0 G/s`）]),
    ([6. 八路向量 `8x8` 归约], 0.16, okcol, [`CPE = 0.0625`（`96.0 G/s`）]),
  )

  for (idx, item) in stages.enumerate() {
    let (lbl, barw, col, val) = item
    let yc = 4.92 - idx * 0.84
    content((7.08, yc + 0.20), anchor: "west", tiny[*#lbl*])
    rect((7.08, yc - 0.22), (7.08 + barw, yc + 0.02), radius: 0.04, fill: col.lighten(20%), stroke: 0.6pt + col)
    content((7.08 + barw + 0.14, yc - 0.10), anchor: "west", tiny(text(fill: col)[*#val*]))
  }
})
