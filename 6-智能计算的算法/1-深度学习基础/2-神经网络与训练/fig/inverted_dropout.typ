#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left: Training mode inverted dropout
  rect((0.0, 1.75), (8.55, 6.55), radius: 0.14, fill: bad.lighten(96%), stroke: 0.85pt + bad)
  content((4.28, 6.1), anchor: "center", text(fill: bad)[训练期：随机置零与倒数放大])

  let ys = (5.15, 4.15, 3.15, 2.15)
  let kept = (true, false, true, false)
  for idx in range(4) {
    let y = ys.at(idx)
    let k = kept.at(idx)
    box-node(draw, (0.45, y - 0.35), (1.95, y + 0.35), tiny[$a_#(idx + 1)$], bg: white, c: ink, w: 0.75pt)
    if k {
      box-node(draw, (2.85, y - 0.35), (5.35, y + 0.35), tiny[$times 1 / (1 - p)$], bg: accent.lighten(90%), c: accent, w: 0.75pt)
      box-node(draw, (6.25, y - 0.35), (8.1, y + 0.35), tiny[$a_#(idx + 1) / (1 - p)$], bg: white, c: accent, w: 0.8pt)
      line((1.95, y), (2.85, y), stroke: 0.8pt + accent, mark: arrow(accent))
      line((5.35, y), (6.25, y), stroke: 0.8pt + accent, mark: arrow(accent))
    } else {
      box-node(draw, (2.85, y - 0.35), (5.35, y + 0.35), tiny[概率 $p$ 屏蔽], bg: grey.lighten(30%), c: bad, w: 0.75pt)
      box-node(draw, (6.25, y - 0.35), (8.1, y + 0.35), tiny[$0$], bg: grey.lighten(40%), c: ink.lighten(35%), w: 0.7pt)
      line((1.95, y), (2.85, y), stroke: (paint: bad, thickness: 0.75pt, dash: "dashed"), mark: arrow(bad))
      line((5.35, y), (6.25, y), stroke: (paint: bad, thickness: 0.75pt, dash: "dashed"), mark: arrow(bad))
    }
  }

  // Right: Evaluation / Inference mode
  rect((9.15, 1.75), (17.7, 6.55), radius: 0.14, fill: accent.lighten(96%), stroke: 0.85pt + accent)
  content((13.42, 6.1), anchor: "center", text(fill: accent)[推理期：全通道零开销恒等直通])

  for idx in range(4) {
    let y = ys.at(idx)
    box-node(draw, (9.65, y - 0.35), (11.25, y + 0.35), tiny[$a_#(idx + 1)$], bg: white, c: ink, w: 0.75pt)
    box-node(draw, (12.2, y - 0.32), (14.65, y + 0.32), tiny[恒等直通], bg: white, c: accent, w: 0.7pt)
    box-node(draw, (15.6, y - 0.35), (17.25, y + 0.35), tiny[$a_#(idx + 1)$], bg: white, c: accent, w: 0.8pt)
    line((11.25, y), (12.2, y), stroke: 0.85pt + accent, mark: arrow(accent))
    line((14.65, y), (15.6, y), stroke: 0.85pt + accent, mark: arrow(accent))
  }

  // Bottom: Expectation alignment
  box-node(draw, (0.5, 0.25), (17.2, 1.35),
    small[期望严格对齐：$EE[tilde(a)_j^("train")] = (1 - p) dot a_j / (1 - p) + p dot 0 = a_j = tilde(a)_j^("eval")$，隐式集成稀疏子网],
    bg: white, c: ink, w: 0.8pt)
})
