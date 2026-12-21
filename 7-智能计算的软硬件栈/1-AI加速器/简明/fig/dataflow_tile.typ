// 三种数据流驻留模式（左）与输出驻留分块算术强度随分块边长的增长（右，留白充裕无重叠）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 左侧：三种张量驻留数据流（用小图块标出谁静止、谁流动）
  content((2.55, 4.35), small[*三种张量驻留数据流*])
  let flows = (
    (3.0, c_comp, [权重驻留（WS）], [权重 $W$ 驻留阵列，输入 $X$ 流过]),
    (1.65, c_mem, [输出驻留（OS）], [FP32 部分和 $Y$ 驻留累加器不出片]),
    (0.3, c_dma,  [输入驻留（IS）], [输入 $X$ 固定片上，轮换权重块 $W$]),
  )
  for (y, col, title, desc) in flows {
    rect((0.0, y), (5.1, y + 1.02), radius: 0.1, fill: col.lighten(90%), stroke: 0.85pt + col)
    rect((0.18, y + 0.22), (0.82, y + 0.8), radius: 0.06, fill: col.lighten(35%), stroke: 0.7pt + col)
    content((0.5, y + 0.51), tiny(text(fill: white)[*驻留*]))
    content((1.05, y + 0.68), anchor: "west", small[*#title*])
    content((1.05, y + 0.32), anchor: "west", tiny(desc))
  }

  // 右侧：输出驻留分块算术强度曲线（K=4096, BF16）
  let ox = 6.7
  let oy = 0.8
  content((ox + 2.9, 4.35), small[*输出驻留分块算术强度（K = 4096）*])
  line((ox, oy), (ox + 5.9, oy), stroke: 0.8pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + 3.2), stroke: 0.8pt + ink, mark: arrow(ink))
  content((ox + 2.95, oy - 0.68), tiny[输出分块边长 $T$（$T times T$ 分块）])
  content((ox - 0.82, oy + 1.6), angle: 90deg, tiny[$I_"tile"$（FLOP/B）])

  // 平衡点参考线 213.3 FLOP/B（满高 2.9 cm 对应 270 FLOP/B）
  let y_r = oy + 213.3 / 270.0 * 2.9
  line((ox, y_r), (ox + 5.6, y_r), stroke: (paint: c_ctrl, thickness: 0.9pt, dash: "dashed"))
  content((ox + 0.15, y_r + 0.18), anchor: "west", tiny(text(fill: c_ctrl)[主流芯片平衡点 ≈ 213 FLOP/B]))

  let pts = ((1, 32, 15.94, 0.22), (2, 64, 31.75, 0.22), (3, 128, 63.02, 0.24), (4, 256, 124.12, 0.26), (5, 512, 240.94, 0.22))
  let prev = none
  for (idx, t, ai, dy) in pts {
    let px = ox + idx * 1.02
    let py = oy + ai / 270.0 * 2.9
    if prev != none { line(prev, (px, py), stroke: 1.3pt + c_comp) }
    circle((px, py), radius: 0.08, fill: c_comp, stroke: 0.6pt + ink)
    line((px, oy), (px, oy - 0.08), stroke: 0.6pt + ink)
    content((px, oy - 0.18), anchor: "north", tiny[#t])
    content((px - 0.18, py + dy), tiny[#calc.round(ai, digits: 0)])
    prev = (px, py)
  }
})
