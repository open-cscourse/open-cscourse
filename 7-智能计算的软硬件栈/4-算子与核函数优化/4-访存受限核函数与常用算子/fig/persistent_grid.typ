// 微小核函数频繁启动气泡对比持久化网格跨步循环、执行图录制与寄存器预取流水。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 上栏：频繁单算子发射时间线
  unit(draw, (0, 3.95), (W, 5.65), [], bg: warn.lighten(95%), c: warn, w: 0.75pt)
  content((0.25, 5.38), anchor: "west", small(text(fill: warn)[*逐算子独立发射时间线（驱动下发开销高于设备微秒级执行耗时）*]))
  for i in range(4) {
    let x0 = 0.30 + i * 3.45
    unit(draw, (x0, 4.68), (x0 + 2.05, 5.12), tiny[主机驱动发射], bg: warn.lighten(84%), c: warn)
    line((x0 + 2.05, 4.68), (x0 + 2.22, 4.52), stroke: 0.7pt + warn, mark: arrow(warn))
    unit(draw, (x0 + 2.15, 4.10), (x0 + 3.08, 4.54), tiny[核执行], bg: white, c: ink)
    if i < 3 {
      unit(draw, (x0 + 3.12, 4.10), (x0 + 3.70, 4.54), tiny[气泡], bg: grey, c: warn)
    }
  }

  // 中栏：持久化网格跨步循环 + 执行图录制
  unit(draw, (0, 2.05), (W, 3.72), [], bg: accent.lighten(94%), c: accent, w: 0.85pt)
  content((0.25, 3.45), anchor: "west", small(text(fill: accent)[*持久化网格跨步循环与 CUDA 图单次提交（消除调度空泡）*]))
  unit(draw, (0.30, 2.74), (2.35, 3.18), tiny[单次图提交], new: true)
  line((2.35, 2.96), (2.68, 2.60), stroke: 0.8pt + accent, mark: arrow(accent))
  for k in range(4) {
    let gx = 2.72 + k * 2.80
    unit(draw, (gx, 2.22), (gx + 2.72, 2.75),
      tiny[常驻块跨步批次 $#(k+1)$], bg: accent.lighten(82%), c: accent)
  }

  // 下栏：访存受限核函数的寄存器预取两级软件流水
  unit(draw, (0, 0.10), (W, 1.82), [], bg: okc.lighten(95%), c: okc, w: 0.8pt)
  content((0.25, 1.55), anchor: "west", small(text(fill: okc)[*网格跨步循环内的寄存器预取软件流水（重叠显存长延迟与片上算术）*]))

  unit(draw, (0.30, 0.82), (3.65, 1.28), tiny[预取第 $0$ 批至 `reg_next`], bg: white, c: okc)
  unit(draw, (3.85, 0.82), (7.25, 1.28), tiny[异步预取第 $1$ 批至 `reg_next`], bg: okc.lighten(85%), c: okc)
  unit(draw, (7.45, 0.82), (10.85, 1.28), tiny[异步预取第 $2$ 批至 `reg_next`], bg: okc.lighten(85%), c: okc)

  unit(draw, (3.85, 0.25), (7.25, 0.72), tiny[计算并向量化写回第 $0$ 批], new: true)
  unit(draw, (7.45, 0.25), (10.85, 0.72), tiny[计算并向量化写回第 $1$ 批], new: true)
  unit(draw, (11.05, 0.25), (13.90, 0.72), tiny[计算写回尾批], new: true)
})
