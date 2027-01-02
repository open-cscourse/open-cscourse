// 图 5：LRU 与 Clock 缺页数对比及 4 工作进程 COW 物理帧节省实测图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左面板：LRU vs Clock 缺页次数（2000 次局部性访存）
  content((4.1, 5.95), anchor: "center", [*LRU 与 Clock 缺页次数对比（2000 次访存）*])

  // 坐标轴
  let ox = 1.15
  let oy = 1.15
  let pw = 6.3
  let ph = 4.2
  line((ox, oy), (ox + pw, oy), stroke: 0.8pt + ink, mark: arrow(ink))
  line((ox, oy), (ox, oy + ph), stroke: 0.8pt + ink, mark: arrow(ink))

  // Y 轴刻度（0..750）
  for v in (0, 250, 500, 750) {
    let y = oy + (v / 750.0) * (ph - 0.35)
    line((ox - 0.08, y), (ox, y), stroke: 0.7pt + ink)
    content((ox - 0.42, y), anchor: "center", tiny[#v])
    if v > 0 {
      line((ox, y), (ox + pw - 0.2, y), stroke: (paint: grey, thickness: 0.6pt, dash: "dashed"))
    }
  }
  content((ox + 0.4, oy + ph + 0.12), anchor: "center", tiny[缺页数])

  let data = (
    (8, 640, 682),
    (12, 309, 388),
    (16, 206, 221),
    (20, 152, 161),
    (24, 110, 115),
  )

  for (idx, (fr, lru_v, clk_v)) in data.enumerate() {
    let cx = ox + 0.70 + idx * 1.18
    let h_lru = (lru_v / 750.0) * (ph - 0.35)
    let h_clk = (clk_v / 750.0) * (ph - 0.35)
    rect((cx - 0.34, oy), (cx - 0.02, oy + h_lru), fill: accent, stroke: 0.5pt + accent.darken(15%))
    rect((cx + 0.02, oy), (cx + 0.34, oy + h_clk), fill: warn.lighten(20%), stroke: 0.5pt + warn)
    content((cx - 0.18, oy + h_lru + 0.18), anchor: "center", text(size: 6.4pt, fill: accent)[#lru_v])
    content((cx + 0.18, oy + h_clk + 0.18), anchor: "center", text(size: 6.4pt, fill: warn)[#clk_v])
    content((cx, oy - 0.28), anchor: "center", tiny[#fr 帧])
  }

  // 左面板图例
  rect((4.95, 4.95), (5.25, 5.18), fill: accent, stroke: none)
  content((5.72, 5.06), anchor: "center", tiny[LRU])
  rect((6.15, 4.95), (6.45, 5.18), fill: warn.lighten(20%), stroke: none)
  content((7.00, 5.06), anchor: "center", tiny[Clock])

  // 右面板：COW 预派生物理帧开销对比（1 父 + 4 子，各写 4 页）
  let rx = 8.95
  content((11.55, 5.95), anchor: "center", [*COW 内存节省（40 页 × 4 子进程）*])

  line((rx, oy), (rx + 4.9, oy), stroke: 0.8pt + ink, mark: arrow(ink))
  line((rx, oy), (rx, oy + ph), stroke: 0.8pt + ink, mark: arrow(ink))

  for v in (0, 50, 100, 150, 200) {
    let y = oy + (v / 220.0) * (ph - 0.35)
    line((rx - 0.08, y), (rx, y), stroke: 0.7pt + ink)
    content((rx - 0.42, y), anchor: "center", tiny[#v])
    if v > 0 {
      line((rx, y), (rx + 4.65, y), stroke: (paint: grey, thickness: 0.6pt, dash: "dashed"))
    }
  }
  content((rx + 0.48, oy + ph + 0.12), anchor: "center", tiny[物理帧])

  // Eager 柱（200 帧）
  let h_eager = (200.0 / 220.0) * (ph - 0.35)
  rect((rx + 0.75, oy), (rx + 1.95, oy + h_eager), fill: warn.lighten(25%), stroke: 0.7pt + warn)
  content((rx + 1.35, oy + h_eager + 0.22), anchor: "center", text(fill: warn, size: 7.4pt)[*200 帧*])
  content((rx + 1.35, oy - 0.28), anchor: "center", tiny[立即拷贝])

  // COW 柱（40 共享 + 16 分裂 = 56 帧）
  let h_shared = (40.0 / 220.0) * (ph - 0.35)
  let h_split = (16.0 / 220.0) * (ph - 0.35)
  rect((rx + 2.85, oy), (rx + 4.05, oy + h_shared), fill: accent, stroke: 0.7pt + accent.darken(15%))
  rect((rx + 2.85, oy + h_shared), (rx + 4.05, oy + h_shared + h_split), fill: ok.lighten(10%), stroke: 0.7pt + ok)
  content((rx + 3.45, oy + h_shared + h_split + 0.24), anchor: "center", text(fill: ok, size: 7.4pt)[*56 帧*])
  content((rx + 3.45, oy - 0.28), anchor: "center", tiny[写时复制])

  // 节省标注框
  unit(draw, (rx + 2.35, 3.05), (rx + 4.65, 4.15),
    text(fill: ok, size: 7.6pt)[*总内存省 72%*\ #tiny[新增帧省 90%]],
    bg: ok.lighten(92%), c: ok, w: 0.8pt)

  // 底部总结
  content((7.3, 0.32), anchor: "center",
    small[工作集越大时 Clock 缺页率迅速逼近 LRU；稀疏写入场景下 COW 可将新增帧压缩九成])
})
