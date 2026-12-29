// 填充、步幅与空洞扩张率协同控制输出尺寸及有效感受野增长。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左框：填充 P、步幅 S 与多层 3x3 小核堆叠线性扩野
  rect((0, 0), (8.4, 6.2), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content((4.2, 5.75), anchor: "center", small[零填充、步幅与小核堆叠线性扩野])

  let s = 0.42
  let x0 = 0.45
  let y0 = 2.65
  for r in range(5) {
    for c in range(5) {
      let edge = (r == 0 or r == 4 or c == 0 or c == 4)
      rect((x0 + c * s, y0 + r * s), (x0 + (c + 1) * s, y0 + (r + 1) * s),
        fill: if edge { grey.lighten(30%) } else { accent.lighten(78%) },
        stroke: if edge { (paint: ink.lighten(35%), thickness: 0.5pt, dash: "dashed") } else { 0.55pt + accent })
    }
  }
  content((x0 + 2.5 * s, 2.22), anchor: "center", tiny[补零 $P=1$ 覆盖 $5 times 5$])

  let x1 = 3.55
  let y1 = 3.07
  for r in range(3) {
    for c in range(3) {
      rect((x1 + c * s, y1 + r * s), (x1 + (c + 1) * s, y1 + (r + 1) * s),
        fill: accent.lighten(62%), stroke: 0.6pt + accent)
    }
  }
  content((x1 + 1.5 * s, 2.22), anchor: "center", tiny[首层 $3 times 3$])

  line((x0 + 5 * s + 0.08, 3.70), (x1 - 0.08, 3.70), stroke: 0.8pt + accent, mark: arrow(accent))
  content(((x0 + 5 * s + x1) / 2, 4.10), anchor: "center", tiny[$S=1$])

  let x2 = 6.15
  let y2 = 3.45
  rect((x2, y2), (x2 + 0.52, y2 + 0.52), fill: accent, stroke: 0.8pt + ink)
  content((x2 + 0.26, y2 + 0.26), anchor: "center", tiny(text(fill: white)[$y$]))
  content((x2 + 0.26, 2.22), anchor: "center", tiny[次层汇聚])

  line((x1 + 3 * s + 0.08, 3.70), (x2 - 0.08, 3.70), stroke: 0.8pt + accent, mark: arrow(accent))
  content(((x1 + 3 * s + x2) / 2, 4.10), anchor: "center", tiny[$3 times 3$])

  unit(draw, (0.35, 0.35), (8.05, 1.72),
    tiny[$m$ 层 $3 times 3$ 感受野为 $(2m+1)^2$ \ 两层 $18 C^2$ 参数比单层 $5 times 5$ 省 $28%$],
    new: true, w: 0.7pt)

  // 右框：空洞扩张率 D 扩大有效核宽与指数级感受野
  rect((8.9, 0), (17.4, 6.2), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content((13.15, 5.75), anchor: "center", small[空洞扩张率 $D$ 稀疏采样与指数扩野])

  let dx = 9.40
  let dy = 2.65
  for r in range(5) {
    for c in range(5) {
      let hit = (calc.rem(r, 2) == 0 and calc.rem(c, 2) == 0)
      rect((dx + c * s, dy + r * s), (dx + (c + 1) * s, dy + (r + 1) * s),
        fill: if hit { ok_col.lighten(65%) } else { white },
        stroke: 0.55pt + (if hit { ok_col } else { ink.lighten(40%) }))
    }
  }
  content((dx + 2.5 * s, 2.22), anchor: "center", tiny[$3 times 3$ 核取 $D=2$])

  unit(draw, (12.05, 2.60), (17.05, 5.05),
    tiny[采样点间隔 $D-1$ 像素 \ $K_"eff" = D(K-1)+1$ \ 零新增参数扩至 $5 times 5$ \ $D=1,2,4$ 级联指数扩野],
    bg: ok_col.lighten(92%), c: ok_col, w: 0.7pt)

  unit(draw, (9.25, 0.35), (17.05, 1.72),
    tiny[$H_"out" = floor((H_"in" + 2P - D(K_H - 1) - 1) / S) + 1$],
    bg: white, c: ink, w: 0.7pt)
})
