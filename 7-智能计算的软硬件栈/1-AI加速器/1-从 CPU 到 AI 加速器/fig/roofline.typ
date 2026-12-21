// 统一 LLM 线性投影层 (K=N=4096, BF16) 在三款主流商用芯片上的 Roofline 落点（对数坐标）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 横轴 log10(I) 从 -0.2 到 3.3 (0.63 到 2000 FLOP/B)，宽 11.2 cm
  // 纵轴 log10(Perf TFLOP/s) 从 0 到 2.7 (1 到 500 TFLOP/s)，高 5.6 cm
  let X(v) = (calc.log(v) + 0.2) * 3.1
  let Y(v) = calc.log(v) * 2.05

  // 坐标轴与网格
  for xv in (1, 10, 100, 1000) {
    line((X(xv), 0), (X(xv), Y(450)), stroke: 0.35pt + luma(220))
    content((X(xv), -0.25), small[#xv], anchor: "north")
  }
  for yv in (1, 10, 100, 300) {
    line((0, Y(yv)), (X(1800), Y(yv)), stroke: 0.35pt + luma(220))
    content((-0.2, Y(yv)), small[#yv], anchor: "east")
  }
  line((0, 0), (X(1850), 0), stroke: 0.8pt + ink, mark: arrow(ink))
  line((0, 0), (0, Y(470)), stroke: 0.8pt + ink, mark: arrow(ink))
  content((X(45), -0.78), small[算术强度 $I$（FLOP/B，对数坐标）])
  content((-1.05, Y(30)), angle: 90deg, small[算力上限（TFLOP/s）])

  // 绘制芯片 Roofline：A100 (312, 1.555 TB/s, R=200.6)、TPU v4 (275, 1.2 TB/s, R=229.2)、昇腾 910 (256, 1.2 TB/s, R=213.3)
  let roof(p, b, col, dashed: false) = {
    let r = p / b
    let x0 = 0.7
    let y0 = x0 * b
    let st = if dashed { (paint: col, thickness: 1.2pt, dash: "dashed") } else { 1.3pt + col }
    line((X(x0), Y(y0)), (X(r), Y(p)), (X(1700), Y(p)), stroke: st)
  }
  roof(312.0, 1.555, c_comp)
  roof(275.0, 1.200, c_ctrl)
  roof(256.0, 1.200, c_mem, dashed: true)

  content((X(1700), Y(312) + 0.16), anchor: "east", tiny(text(fill: c_comp)[A100 SXM 40 GB（312 TFLOP/s，R=200.6）]))
  content((X(1700), Y(275) - 0.16), anchor: "east", tiny(text(fill: c_ctrl)[TPU v4（275 TFLOP/s，R=229.2）]))
  content((X(1700), Y(256) - 0.44), anchor: "east", tiny(text(fill: c_mem)[昇腾 910（256 TFLOP/s，R=213.3）]))

  // 标出 Decode (M=1, I=1.00)、M=64 (I=62.06)、M=256 (I=227.56)、Prefill (M=2048, I=1024)
  for (iv, lbl, dx, dy) in (
    (1.00, [Decode\ M=1], 0.35, 0.35),
    (62.06, [M=64], 0.0, 0.45),
    (227.56, [M=256], 0.15, -0.55),
    (1024.0, [Prefill\ M=2048], -0.35, -0.55),
  ) {
    let yv = calc.min(312.0, iv * 1.555)
    line((X(iv), 0), (X(iv), Y(yv)), stroke: (paint: c_inter, thickness: 0.6pt, dash: "dotted"))
    circle((X(iv), Y(yv)), radius: 0.08, fill: c_ctrl, stroke: 0.5pt + ink)
    content((X(iv) + dx, Y(yv) + dy), tiny(align(center, lbl)))
  }

  content((X(10), Y(130)), tiny(text(fill: c_inter)[带宽受限区（斜线）]))
  content((X(620), Y(40)), tiny(text(fill: c_comp)[计算受限区（水平屋顶）]))
})
