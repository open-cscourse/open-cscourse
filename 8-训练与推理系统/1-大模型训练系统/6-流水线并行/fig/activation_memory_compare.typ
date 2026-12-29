#import "@preview/cetz:0.5.3"
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#let bad = rgb("#C92A2A")
#let accent_md = rgb("#66D9E8")
#let bad_lt = rgb("#FFC9C9")
#let muted = rgb("#64748B")
#let panel_bg = rgb("#F8FAFC")

#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 8.5pt, fill: ink)

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // 左面板：阶段 0 峰值激活随微批次数 m 的增长对比 (p = 4)
  rect((0.2, 0.35), (7.85, 5.50), fill: panel_bg, stroke: 0.6pt + rgb("#CBD5E1"), radius: 3pt)
  content((4.0, 5.10), text(weight: "bold", size: 8.4pt)[阶段 0 峰值驻留激活份数（$p=4$）])

  let lx = 1.25
  let ly = 1.15
  line((lx, ly), (7.4, ly), stroke: 0.7pt + ink)
  line((lx, ly), (lx, ly + 3.45), stroke: 0.7pt + ink)

  for val in (4, 8, 16, 32) {
    let yv = ly + val * 0.095
    line((lx - 0.08, yv), (lx, yv), stroke: 0.6pt + muted)
    content((lx - 0.16, yv), anchor: "east", text(size: 7.2pt, fill: muted)[#val])
  }

  // 显存容量警戒线放在左侧空白区 (m=4/8 上方)，绝不与右侧高柱重叠
  let y_oom = ly + 12 * 0.095
  line((lx, y_oom), (7.35, y_oom), stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"))
  content((lx + 0.15, y_oom + 0.20), anchor: "west", text(size: 7.1pt, fill: bad)[单卡容量上限])

  let ms = (4, 8, 16, 32)
  for idx in range(4) {
    let mval = ms.at(idx)
    let cx = lx + 0.95 + idx * 1.45
    let hg = mval * 0.095
    rect((cx - 0.38, ly), (cx - 0.04, ly + hg), fill: bad_lt, stroke: 0.8pt + bad)
    content((cx - 0.21, ly + hg + 0.18), text(size: 7pt, fill: bad)[#mval])

    let hf = 4 * 0.095
    rect((cx + 0.04, ly), (cx + 0.38, ly + hf), fill: accent_md, stroke: 0.8pt + accent)
    content((cx + 0.21, ly + hf + 0.18), text(size: 7pt, fill: accent)[4])

    content((cx, ly - 0.28), text(size: 7.3pt)[$m=#mval$])
  }
  content((4.1, 0.56), text(size: 7.4pt)[GPipe 随 $m$ 线性增长，1F1B 恒定封顶为 $p=4$])

  // 右面板：m = 32 时四个阶段的驻留激活分布与前段倾斜
  rect((8.35, 0.35), (16.1, 5.50), fill: panel_bg, stroke: 0.6pt + rgb("#CBD5E1"), radius: 3pt)
  content((12.2, 5.10), text(weight: "bold", size: 8.4pt)[$m=32$ 时各阶段驻留份数（前重后轻倾斜）])

  // 横向单行图例置于柱顶上方空白带 y = 4.62
  rect((9.55, 4.50), (9.92, 4.72), fill: bad_lt, stroke: 0.7pt + bad)
  content((10.02, 4.61), anchor: "west", text(size: 7.2pt)[GPipe ($m$)])
  rect((12.45, 4.50), (12.82, 4.72), fill: accent_md, stroke: 0.7pt + accent)
  content((12.92, 4.61), anchor: "west", text(size: 7.2pt)[1F1B ($p-s$)])

  let rx = 9.35
  let ry = 1.15
  line((rx, ry), (15.65, ry), stroke: 0.7pt + ink)
  line((rx, ry), (rx, ry + 3.20), stroke: 0.7pt + ink)

  for s in range(4) {
    let cx = rx + 0.95 + s * 1.45
    rect((cx - 0.38, ry), (cx - 0.04, ry + 2.65), fill: bad_lt, stroke: 0.8pt + bad)
    content((cx - 0.21, ry + 2.84), text(size: 7pt, fill: bad)[32])

    let fb_slots = 4 - s
    let h_fb = fb_slots * 0.24
    rect((cx + 0.04, ry), (cx + 0.38, ry + h_fb), fill: accent_md, stroke: 0.8pt + accent)
    content((cx + 0.21, ry + h_fb + 0.18), text(size: 7.3pt, fill: accent, weight: "bold")[#fb_slots])

    content((cx, ry - 0.28), text(size: 7.3pt)[阶段 #s])
  }
  content((12.25, 0.56), text(size: 7.4pt)[阶段 0 需驻留 $4$ 份，末阶段仅驻留 $1$ 份])
})
