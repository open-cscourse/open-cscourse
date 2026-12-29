// 7.3.3 按体积降序二维时间—字节偏移静态工作区装箱布局（对应 test.py 测试 6）
#import "common.typ": *
#show: page-setup

#canvas(length: 0.78cm, {
  import draw: *

  // 左侧二维坐标系：横轴时间步 0..5，纵轴物理偏移 0..36 MiB
  let ox = 1.45
  let oy = 1.10
  let cw = 1.65   // 6 步共 9.90 宽
  let mh = 0.165  // 36 MiB 共 5.94 高

  rect((ox, oy), (ox + 6 * cw, oy + 36 * mh), fill: white, stroke: 0.85pt + grey-s)

  for m_tick in (0, 8, 12, 16, 24, 28, 36) {
    let ty = oy + m_tick * mh
    line((ox - 0.12, ty), (ox + 6 * cw, ty),
      stroke: (paint: grey-s.lighten(55%), thickness: 0.5pt, dash: "dotted"))
    content((ox - 0.20, ty), anchor: "east", sm([#str(m_tick)M]))
  }
  for step in range(6) {
    let sx = ox + (step + 0.5) * cw
    content((sx, oy - 0.35), anchor: "center", sm([步#str(step)]))
    if step > 0 {
      line((ox + step * cw, oy), (ox + step * cw, oy + 36 * mh),
        stroke: (paint: grey-s.lighten(65%), thickness: 0.5pt))
    }
  }
  content((ox + 3 * cw, oy - 0.82), anchor: "center", sm[拓扑执行时间步（纵轴为工作区字节偏移 MiB）])

  // 6 个张量装箱矩形（严格对应 plan_static_memory_by_size 输出）
  let blocks = (
    ([`T1` (12M) \ #sm[`0..12`]], 1, 2, 0, 12, green-s, green-f),
    ([`T3` (16M，首放) \ #sm[`0..16`]], 3, 4, 0, 16, blue-s, blue-f),
    ([`T5` \ #sm[`0..8`]], 5, 5, 0, 8, orange-s, orange-f),
    ([`T2` (12M) \ #sm[`16..28`]], 2, 3, 16, 12, orange-s, orange-f),
    ([`T4` (8M) \ #sm[`16..24`]], 4, 5, 16, 8, green-s, green-f),
    ([`T0` (8M，跨分支残差 `[0,4]`，偏移 `28..36`)], 0, 4, 28, 8, blue-s, blue-f),
  )
  for (lbl, b_s, d_s, off_m, sz_m, sc, fc) in blocks {
    let rx1 = ox + b_s * cw + 0.06
    let rx2 = ox + (d_s + 1) * cw - 0.06
    let ry1 = oy + off_m * mh + 0.05
    let ry2 = oy + (off_m + sz_m) * mh - 0.05
    box-node(draw, (rx1, ry1), (rx2, ry2), lbl, fill-c: fc, stroke-c: sc, rad: 0.10)
  }

  let top_y = oy + 36 * mh
  line((ox, top_y), (ox + 6 * cw, top_y), stroke: (paint: red-s, thickness: 1.1pt, dash: "dashed"))
  content((ox + 3 * cw, top_y + 0.36), anchor: "center",
    text(fill: red-s, weight: "medium")[统一静态工作区峰值 36 MiB（达到步 3 并发活跃下界）])

  // 右侧三种分配策略峰值对比卡片
  let cx = ox + 6 * cw + 0.65
  let cw2 = 5.45
  box-node(draw, (cx, 5.45), (cx + cw2, 7.04),
    [无复用独立分配 \ #sm[累加总和 64 MiB]], fill-c: grey-f, stroke-c: grey-s)
  box-node(draw, (cx, 3.30), (cx + cw2, 4.95),
    [时间序最佳适配 \ #sm(text(fill: orange-s)[步 3 遇 12M 窄洞，峰值 48 MiB])],
    fill-c: orange-f, stroke-c: orange-s)
  box-node(draw, (cx, 1.10), (cx + cw2, 2.80),
    [按体积降序贪心装箱 \ #sm(text(fill: green-s)[大块贴底对齐，峰值 36 MiB])],
    fill-c: green-f, stroke-c: green-s)
})
