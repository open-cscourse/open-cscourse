// 三种数据流驻留模式（左）与输出驻留分块算术强度随分块边长的增长（右）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左侧：三种驻留模式示意
  content((2.6, 4.15), small[*三种张量驻留数据流*])
  let flows = (
    (2.85, c_comp, [权重驻留（WS）], [权重固定阵列内，激活流过]),
    (1.55, c_mem,  [输出驻留（OS）], [FP32 部分和驻留累加器不出片]),
    (0.25, c_dma,  [输入驻留（IS）], [输入激活固定片上，权重轮换]),
  )
  for (y, col, title, desc) in flows {
    box_role(draw, (0.0, y), (5.2, y + 0.95), align(center)[#small[*#title*] \ #tiny(desc)], role: col)
  }

  // 右侧：输出驻留分块 I_tile 曲线（K=4096, BF16）
  let ox = 6.6
  let oy = 0.45
  content((ox + 2.9, 4.15), small[*输出驻留分块算术强度（K=4096）*])
  line((ox, oy), (ox + 5.7, oy), stroke: 0.8pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + 3.25), stroke: 0.8pt + ink, mark: arrow(ink))
  content((ox + 2.85, oy - 0.42), tiny[分块尺寸 $T times T$])
  content((ox - 0.72, oy + 1.6), angle: 90deg, tiny[$I_"tile"$（FLOP/B）])

  // 平衡点参考线 213.3 FLOP/B（满高 3.0 cm 对应 260 FLOP/B）
  let y_r = oy + 213.3 / 260.0 * 3.0
  line((ox, y_r), (ox + 5.4, y_r), stroke: (paint: c_ctrl, thickness: 0.9pt, dash: "dashed"))
  content((ox + 0.15, y_r + 0.16), anchor: "west", tiny(text(fill: c_ctrl)[典型平衡点 ≈ 213 FLOP/B]))

  let pts = ((1, 32, 15.94), (2, 64, 31.75), (3, 128, 63.02), (4, 256, 124.12), (5, 512, 240.94))
  let prev = none
  for (idx, t, ai) in pts {
    let px = ox + idx * 0.98
    let py = oy + ai / 260.0 * 3.0
    if prev != none { line(prev, (px, py), stroke: 1.2pt + c_comp) }
    circle((px, py), radius: 0.075, fill: c_comp, stroke: 0.5pt + ink)
    content((px, oy - 0.15), anchor: "north", tiny[#t])
    content((px - 0.05, py + 0.18), tiny[#calc.round(ai, digits: 0)])
    prev = (px, py)
  }
})
