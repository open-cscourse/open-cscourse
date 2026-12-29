// Code coverage vs functional cross coverage convergence & hole filling
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left panel: Convergence curves
  rect((0, 0), (8.90, 7.35), radius: 0.14, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(35%))
  content((4.45, 6.92), anchor: "center", small[*覆盖率随仿真拍数收敛曲线*])

  // Axes
  line((1.25, 1.25), (8.35, 1.25), stroke: 0.85pt + ink, mark: arrow(ink))
  line((1.25, 1.25), (1.25, 6.25), stroke: 0.85pt + ink, mark: arrow(ink))
  content((8.20, 0.75), anchor: "east", tiny[仿真周期（0 至 400 拍）])
  content((0.72, 5.95), anchor: "center", tiny[100%])
  content((0.72, 4.35), anchor: "center", tiny[66.7%])
  content((0.72, 1.25), anchor: "center", tiny[0%])

  // 100% dashed reference
  line((1.25, 5.95), (8.05, 5.95), stroke: (paint: ink.lighten(45%), thickness: 0.6pt, dash: "dashed"))

  // Code coverage curve (fast to 100%)
  line((1.25, 1.25), (2.20, 4.65), (3.30, 5.95), (7.95, 5.95),
    stroke: (paint: accent, thickness: 1.15pt, dash: "dashed"))
  content((5.75, 6.28), anchor: "center", tiny(text(fill: accent)[*代码行覆盖率迅速达 100%*]))

  // Guided cross coverage curve (reaches 100% at 240 cycles)
  line((1.25, 1.25), (2.65, 3.60), (4.20, 5.05), (5.35, 5.95), (7.95, 5.95),
    stroke: 1.25pt + okcol)
  circle((5.35, 5.95), radius: 0.10, fill: okcol, stroke: 0.7pt + okcol)
  content((6.55, 5.25), anchor: "center", tiny(text(fill: okcol)[*三段加权 240 拍满覆盖*]))

  // Naive light-load random curve (stalls at 66.7% = 8/12)
  line((1.25, 1.25), (2.50, 3.55), (3.85, 4.35), (7.95, 4.35),
    stroke: 1.2pt + bad)
  content((5.95, 3.85), anchor: "center", tiny(text(fill: bad)[*轻载随机停滞于 66.7% (8/12 仓)*]))

  // Right panel: 3x4 FIFO cross coverage matrix
  rect((9.30, 0), (17.20, 7.35), radius: 0.14, fill: grey.lighten(60%), stroke: 0.75pt + ink.lighten(35%))
  content((13.25, 6.92), anchor: "center", small[*同步队列 3×4 功能交叉覆盖仓*])

  let cols = ([空闲], [仅写], [仅读], [同拍读写])
  for c in range(4) {
    content((11.62 + c * 1.48, 6.22), anchor: "center", tiny[*#cols.at(c)*])
  }

  let states = ([空态], [半满], [满态])
  for r in range(3) {
    let yb = 5.05 - r * 1.22
    content((10.12, yb + 0.42), anchor: "center", tiny[*#states.at(r)*])
    for c in range(4) {
      let xl = 10.92 + c * 1.48
      let easy = r < 2
      boxnode(draw, (xl, yb), (xl + 1.36, yb + 0.84),
        tiny[#if easy [常规命中] else [补洞命中]],
        bg: if easy { okcol.lighten(84%) } else { warm.lighten(84%) },
        c: if easy { okcol } else { warm }, w: 0.75pt, r: 0.08)
    }
  }

  boxnode(draw, (9.65, 0.42), (16.85, 1.85),
    small[*双覆盖达 100% 且记分板零失配*\ 方可签署前端功能冻结],
    bg: okcol.lighten(90%), c: okcol, w: 0.85pt)
})
