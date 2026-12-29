// 9.1.8 检查点-回滚恢复时间轴与 Young-Daly 最优检查点周期 U 形曲线
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.10

  // 上部 检查点-回滚恢复时间轴
  unit(draw, (0, 4.74), (W, 6.26), [], bg: grey.lighten(55%), c: ink.lighten(40%), w: 0.65pt)
  content((W / 2, 6.00), anchor: "center", small[*大规模训练检查点-回滚恢复（Checkpoint-Restart）时间轴与两项对偶损耗*])

  unit(draw, (0.35, 5.02), (3.15, 5.68), tiny[有效训练步长 $tau$], bg: ok.lighten(88%), c: ok, w: 0.75pt)
  unit(draw, (3.15, 5.02), (4.35, 5.68), tiny[写盘 $C_"ckpt"$], new: true, w: 0.75pt)
  unit(draw, (4.35, 5.02), (7.15, 5.68), tiny[有效训练步长 $tau$], bg: ok.lighten(88%), c: ok, w: 0.75pt)
  unit(draw, (7.15, 5.02), (8.35, 5.68), tiny[写盘 $C_"ckpt"$], new: true, w: 0.75pt)
  unit(draw, (8.35, 5.02), (10.05, 5.68), tiny[白跑期望 $tau / 2$], bg: warn.lighten(88%), c: warn, w: 0.75pt)
  unit(draw, (10.15, 5.02), (11.75, 5.68), tiny[故障回滚加载], bg: gold.lighten(88%), c: gold, w: 0.75pt)
  unit(draw, (11.75, 5.02), (13.75, 5.68), tiny[从最近快照续跑], bg: ok.lighten(88%), c: ok, w: 0.75pt)
  content((10.05, 4.86), anchor: "center", tiny(text(fill: warn)[#sym.arrow.t 硬件中断]))

  // 下左 Young-Daly U 形总开销曲线（MTTF = 5h = 300 min）
  unit(draw, (0, 0.08), (7.75, 4.48), [], bg: white, c: ink, w: 0.75pt)
  content((3.88, 4.20), anchor: "center", small[*Young-Daly 总损耗率 $W(tau) = C_"ckpt" / tau + tau / (2 M)$ U 形曲线*])

  // 绘图区 x: [0.95, 7.35] 对应 tau in [0, 80 min], y: [0.74, 3.74] 对应 waste in [0%, 30%]
  let ox = 0.95
  let oy = 0.74
  let sx = 6.20 / 80.0
  let sy = 2.90 / 0.30

  line((ox, oy), (7.40, oy), stroke: 0.8pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, 3.82), stroke: 0.8pt + ink, mark: arrow(ink))
  content((7.38, 0.44), anchor: "east", tiny[检查点间隔 $tau$（分钟，$M = 300 "min"$）])
  content((1.05, 3.76), anchor: "west", tiny[算力损耗率 $W(tau)$])

  for (m_val, lbl) in ((10, [10]), (35, [35]), (60, [60])) {
    let px = ox + m_val * sx
    line((px, oy), (px, oy - 0.08), stroke: 0.7pt + ink)
    content((px, oy - 0.24), anchor: "center", tiny[#lbl])
  }
  for (w_val, lbl) in ((0.10, [10%]), (0.20, [20%])) {
    let py = oy + w_val * sy
    line((ox - 0.08, py), (ox, py), stroke: 0.7pt + ink)
    content((ox - 0.14, py), anchor: "east", tiny[#lbl])
  }

  // 回滚线性项 tau / (2 * 300)
  line((ox + 2 * sx, oy + (2.0 / 600.0) * sy), (ox + 78 * sx, oy + (78.0 / 600.0) * sy),
    stroke: (paint: ink.lighten(35%), thickness: 0.75pt, dash: "dashed"))
  content((6.25, 1.56), anchor: "center", tiny[回滚损耗 $tau / (2 M)$])

  // 同步写盘曲线 C = 2 min (120 s)
  let pts_sync = ()
  for tm in range(8, 79, step: 2) {
    let w = 2.0 / tm + tm / 600.0
    if w <= 0.295 {
      pts_sync.push((ox + tm * sx, oy + w * sy))
    }
  }
  line(..pts_sync, stroke: 1.35pt + warn)

  // 同步最优点 tau = 34.64 min, w = 11.55%
  let x_sopt = ox + 34.64 * sx
  let y_sopt = oy + 0.1155 * sy
  circle((x_sopt, y_sopt), radius: 0.09, fill: warn, stroke: none)
  content((x_sopt + 0.15, y_sopt + 0.42), anchor: "west",
    tiny(text(fill: warn)[*同步落盘* ($C = 120 "s"$)\ $tau_"opt" approx 34.6 "min"$，损耗 $11.5%$]))

  // 异步内存快照曲线 C = 0.05 min (3 s)
  let pts_async = ()
  for tm in range(1, 79, step: 2) {
    let w = 0.05 / tm + tm / 600.0
    if w <= 0.28 {
      pts_async.push((ox + tm * sx, oy + w * sy))
    }
  }
  line(..pts_async, stroke: 1.35pt + ok)

  let x_aopt = ox + 5.48 * sx
  let y_aopt = oy + 0.0183 * sy
  circle((x_aopt, y_aopt), radius: 0.09, fill: ok, stroke: none)
  content((x_aopt + 0.18, y_aopt + 0.22), anchor: "west",
    tiny(text(fill: ok)[*异步内存快照* ($C = 3 "s"$，$tau_"opt" approx 5.5 "min"$，损耗仅 $1.8%$)]))

  // 下右 系统容错工程策略对照
  unit(draw, (8.05, 0.08), (W, 4.48), [], bg: white, c: ink, w: 0.75pt)
  content((11.08, 4.20), anchor: "center", small[*面向故障的跨层容错与韧性工程*])

  unit(draw, (8.32, 2.76), (13.82, 3.88),
    align(center)[#text(fill: accent)[*求解最优点* $tau_"opt" approx sqrt(2 dot C_"ckpt" dot M)$]\
      #tiny[过频保存浪费正常写 I/O，过疏保存放大回滚白跑\ 分层异步快照将 $C_"ckpt"$ 压至秒级，有效算力达 $98.2%$]],
    new: true, w: 0.8pt)

  unit(draw, (8.32, 1.48), (13.82, 2.60),
    align(center)[#text(fill: ok)[*内存后台擦洗（Memory Scrubbing）*]\
      #tiny[空闲周期后台轮询全量 ECC 行，在第二位软错误累积\ 形成双错宕机前，主动纠正并回写潜伏的单比特翻转]],
    bg: ok.lighten(92%), c: ok, w: 0.8pt)

  unit(draw, (8.32, 0.24), (13.82, 1.34),
    align(center)[#text(fill: gold)[*云与 AI 韧性防线*]\
      #tiny[机柜与供电故障域隔离、非核心功能优雅降级\ 背压限流阻断重试雪崩、生产环境混沌工程主动演练]],
    bg: gold.lighten(92%), c: gold, w: 0.8pt)
})
