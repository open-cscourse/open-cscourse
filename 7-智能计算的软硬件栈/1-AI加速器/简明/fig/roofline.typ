// 统一 LLM 线性投影层 (K=N=4096, BF16) 在三款主流商用芯片上的 Roofline 落点（无文字重叠）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let X(v) = (calc.log(v) + 0.25) * 3.15
  let Y(v) = calc.log(v) * 2.1

  // 网格与坐标轴
  for xv in (1, 10, 100, 1000) {
    line((X(xv), 0), (X(xv), Y(480)), stroke: 0.35pt + luma(222))
    content((X(xv), -0.22), small[#xv], anchor: "north")
  }
  for yv in (1, 10, 100, 300) {
    line((0, Y(yv)), (X(2200), Y(yv)), stroke: 0.35pt + luma(222))
    content((-0.2, Y(yv)), small[#yv], anchor: "east")
  }
  line((0, 0), (X(2350), 0), stroke: 0.85pt + ink, mark: arrow(ink))
  line((0, 0), (0, Y(500)), stroke: 0.85pt + ink, mark: arrow(ink))
  content((X(48), -0.72), small[算术强度 $I$（FLOP/B，对数坐标）])
  content((-1.0, Y(26)), angle: 90deg, small[算力上限（TFLOP/s）])

  // 三条芯片 Roofline
  let roof(p, b, col, dashed: false) = {
    let r = p / b
    let x0 = 0.65
    let y0 = x0 * b
    let st = if dashed { (paint: col, thickness: 1.25pt, dash: "dashed") } else { 1.35pt + col }
    line((X(x0), Y(y0)), (X(r), Y(p)), (X(2050), Y(p)), stroke: st)
  }
  roof(312.0, 1.555, c_comp)
  roof(275.0, 1.200, c_ctrl)
  roof(256.0, 1.200, c_mem, dashed: true)

  // 左上角清爽独立图例框（绝不与曲线和数据点碰撞）
  rect((0.35, Y(82)), (5.65, Y(455)), radius: 0.1, fill: white, stroke: 0.6pt + luma(195))
  line((0.55, Y(325)), (1.15, Y(325)), stroke: 1.35pt + c_comp)
  content((1.3, Y(325)), anchor: "west", tiny[A100 SXM 40 GB（312 TFLOP/s，R = 200.6）])
  line((0.55, Y(195)), (1.15, Y(195)), stroke: 1.35pt + c_ctrl)
  content((1.3, Y(195)), anchor: "west", tiny[TPU v4（275 TFLOP/s，R = 229.2）])
  line((0.55, Y(115)), (1.15, Y(115)), stroke: (paint: c_mem, thickness: 1.25pt, dash: "dashed"))
  content((1.3, Y(115)), anchor: "west", tiny[昇腾 910（256 TFLOP/s，R = 213.3）])

  // 四个关键工作点（位置彼此错开、用指引线清晰指向圆点）
  let pts = (
    (1.00,   [Decode（M = 1）\ 仅 0.5% 利用率], 2.25, -0.18),
    (62.06,  [M = 64\ 31% 利用率],              -1.25, 0.48),
    (227.56, [临界批量 M = 256],                 -0.35, 0.52),
    (1024.0, [Prefill（M = 2048）\ 越过平衡点],  -0.15, -1.25),
  )
  for (iv, lbl, dx, dy) in pts {
    let yv = calc.min(312.0, iv * 1.555)
    let px = X(iv)
    let py = Y(yv)
    line((px, 0), (px, py), stroke: (paint: luma(170), thickness: 0.6pt, dash: "dotted"))
    circle((px, py), radius: 0.085, fill: c_ctrl, stroke: 0.6pt + ink)
    line((px, py), (px + dx * 0.62, py + dy * 0.62), stroke: 0.55pt + ink)
    content((px + dx, py + dy), tiny(align(center, lbl)))
  }

  content((X(19), Y(6.5)), tiny(text(fill: c_inter)[带宽受限区（斜线）]))
  content((X(620), Y(16)), tiny(text(fill: c_comp)[计算受限区（水平屋顶）]))
})
