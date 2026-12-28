// 7.3.3 张量活跃生命周期闭区间与按体积降序二维时间—地址静态显存偏移装箱图（严格对应 test.py 测试 6）。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽度 14.20 cm，左栏 5.85 cm，间隙 0.45 cm，右栏 7.90 cm

  // --- 左栏 活跃生命周期区间图 ---
  let x0 = 0.0
  let lw = 5.85
  rect((x0, 0.10), (x0 + lw, 6.25), radius: 0.12, fill: grey.lighten(40%), stroke: 0.8pt + ink)
  content((x0 + lw / 2, 5.92), anchor: "center", small[*（a）拓扑执行步下的活跃生命周期区间*])

  // 时间刻度 步 0..5
  let gx0 = 1.62
  let dt = 0.72
  for step in range(6) {
    let tx = gx0 + step * dt
    line((tx, 1.92), (tx, 5.42), stroke: (paint: ink.lighten(65%), thickness: 0.5pt, dash: "dotted"))
    content((tx, 5.56), anchor: "center", tiny([步#str(step)]))
  }

  // T0..T5 生命周期条
  let bars = (
    (5.02, [T0 (8M)], 0, 4, accent),
    (4.47, [T1 (12M)], 1, 2, okcol),
    (3.92, [T2 (12M)], 2, 3, amber),
    (3.37, [T3 (16M)], 3, 4, accent),
    (2.82, [T4 (8M)], 4, 5, okcol),
    (2.27, [T5 (8M)], 5, 5, amber),
  )
  for (yc, lbl, b_step, d_step, col) in bars {
    content((1.35, yc), anchor: "east", tiny[*#lbl*])
    let pad = if b_step == d_step { 0.34 } else { 0.24 }
    let bx1 = gx0 + b_step * dt - pad
    let bx2 = gx0 + d_step * dt + pad
    rect((bx1, yc - 0.18), (bx2, yc + 0.18), radius: 0.07, fill: col.lighten(82%), stroke: 0.8pt + col)
    content(((bx1 + bx2) / 2, yc), anchor: "center", tiny(raw("[" + str(b_step) + "," + str(d_step) + "]")))
  }

  unit(draw, (x0 + 0.20, 0.24), (x0 + lw - 0.20, 1.72),
    align(center)[#tiny[*三种策略峰值显存对比* \ 朴素独立分配累加总和为 `64 MiB` \ 时间序最佳适配在第 `3` 步遇碎片升至 `48 MiB` \ 按体积降序贪心装箱精确达到理论下界 `36 MiB`]],
    bg: white, c: ink, w: 0.7pt)

  // --- 右栏 二维时间 x 字节偏移矩形装箱图 ---
  let x1 = lw + 0.45  // 6.30
  let rw = 7.90       // x1 + rw = 14.20 cm
  rect((x1, 0.10), (x1 + rw, 6.25), radius: 0.12, fill: accent.lighten(96%), stroke: 0.8pt + accent)
  content((x1 + rw / 2, 5.92), anchor: "center", small(text(fill: accent)[*（b）按体积降序贪心分配的统一静态工作区（36 MiB）*]))

  // 二维坐标系 原点 (ox, oy)
  let ox = x1 + 1.15
  let oy = 0.88
  let cw = 1.02   // 每个时间步宽 1.02 cm，6 步共 6.12 cm
  let mh = 0.118  // 每 MiB 高 0.118 cm，36 MiB 共 4.248 cm

  // 坐标网格与纵轴刻度 0, 8, 12, 16, 24, 28, 36 MiB
  rect((ox, oy), (ox + 6 * cw, oy + 36 * mh), fill: white, stroke: 0.75pt + ink)
  for m_tick in (0, 8, 12, 16, 24, 28, 36) {
    let ty = oy + m_tick * mh
    line((ox - 0.08, ty), (ox + 6 * cw, ty), stroke: (paint: ink.lighten(70%), thickness: 0.45pt, dash: "dotted"))
    content((ox - 0.14, ty), anchor: "east", tiny[#str(m_tick)M])
  }
  for step in range(6) {
    let sx = ox + (step + 0.5) * cw
    content((sx, oy - 0.25), anchor: "center", tiny([步#str(step)]))
    if step > 0 {
      line((ox + step * cw, oy), (ox + step * cw, oy + 36 * mh), stroke: (paint: ink.lighten(75%), thickness: 0.45pt))
    }
  }
  content((ox + 3 * cw, oy - 0.58), anchor: "center", tiny[*拓扑执行时间步*])

  // 绘制 6 个张量矩形
  let rects = (
    ([*T1* (12M) \ 偏移 `0..12`], 1, 2, 0, 12, okcol),
    ([*T3* (16M，首放) \ 偏移 `0..16`], 3, 4, 0, 16, accent),
    ([*T5* \ `0..8`], 5, 5, 0, 8, amber),
    ([*T2* (12M) \ 偏移 `16..28`], 2, 3, 16, 12, amber),
    ([*T4* (8M) \ 偏移 `16..24`], 4, 5, 16, 8, okcol),
    ([*T0* (8M，跨分支残差 `[0,4]`)，偏移 `28..36`], 0, 4, 28, 8, accent),
  )
  for (label, b_s, d_s, off_m, sz_m, col) in rects {
    let rx1 = ox + b_s * cw + 0.04
    let rx2 = ox + (d_s + 1) * cw - 0.04
    let ry1 = oy + off_m * mh + 0.03
    let ry2 = oy + (off_m + sz_m) * mh - 0.03
    rect((rx1, ry1), (rx2, ry2), radius: 0.07, fill: col.lighten(82%), stroke: 0.85pt + col)
    content(((rx1 + rx2) / 2, (ry1 + ry2) / 2), anchor: "center", align(center, tiny(label)))
  }

  // 顶部峰值天花板线
  let top_y = oy + 36 * mh
  line((ox, top_y), (ox + 6 * cw, top_y), stroke: (paint: warn, thickness: 1.05pt, dash: "dashed"))
  content((ox + 3 * cw, top_y + 0.24), anchor: "center", tiny(text(fill: warn)[*静态工作区峰值上限 36 MiB（较无复用 64 MiB 压缩 43.75%）*]))
})
