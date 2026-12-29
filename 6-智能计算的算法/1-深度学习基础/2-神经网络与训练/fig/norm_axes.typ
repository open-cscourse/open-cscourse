#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Panel 1: BatchNorm
  rect((0.0, 0.3), (5.55, 6.4), radius: 0.14, fill: bad.lighten(96%), stroke: 0.85pt + bad)
  content((2.78, 5.95), anchor: "center", text(fill: bad)[批归一化 BatchNorm])
  content((2.78, 5.35), anchor: "center", tiny[纵轴批样本 $B$，横轴通道 $d$])

  for r in range(3) {
    for c in range(4) {
      let x0 = 1.08 + c * 0.88
      let y0 = 2.95 + r * 0.65
      let hi = (c == 1)
      rect((x0, y0), (x0 + 0.72, y0 + 0.50),
        fill: if hi { bad.lighten(76%) } else { white },
        stroke: 0.7pt + (if hi { bad } else { ink.lighten(35%) }))
    }
  }

  box-node(draw, (0.35, 0.65), (5.2, 2.45),
    tiny[单通道跨批求均值方差\ 推理需冻结滑动统计量],
    bg: white, c: bad, w: 0.75pt)

  // Panel 2: LayerNorm
  rect((6.12, 0.3), (11.68, 6.4), radius: 0.14, fill: accent.lighten(96%), stroke: 0.85pt + accent)
  content((8.9, 5.95), anchor: "center", text(fill: accent)[层归一化 LayerNorm])
  content((8.9, 5.35), anchor: "center", tiny[单样本独立，无关批大小])

  for r in range(3) {
    for c in range(4) {
      let x0 = 7.20 + c * 0.88
      let y0 = 2.95 + r * 0.65
      let hi = (r == 1)
      rect((x0, y0), (x0 + 0.72, y0 + 0.50),
        fill: if hi { accent.lighten(74%) } else { white },
        stroke: 0.7pt + (if hi { accent } else { ink.lighten(35%) }))
    }
  }

  box-node(draw, (6.47, 0.65), (11.33, 2.45),
    tiny[单样本跨通道均值方差\ 训练与推理算术一致],
    bg: white, c: accent, w: 0.75pt)

  // Panel 3: RMSNorm
  rect((12.25, 0.3), (17.8, 6.4), radius: 0.14, fill: grey.lighten(55%), stroke: 0.85pt + ink)
  content((15.02, 5.95), anchor: "center", [均方根 RMSNorm])
  content((15.02, 5.35), anchor: "center", tiny[仅按单样本均方根缩放])

  for r in range(3) {
    for c in range(4) {
      let x0 = 13.32 + c * 0.88
      let y0 = 2.95 + r * 0.65
      let hi = (r == 1)
      rect((x0, y0), (x0 + 0.72, y0 + 0.50),
        fill: if hi { accent.lighten(82%) } else { white },
        stroke: 0.7pt + (if hi { ink } else { ink.lighten(35%) }))
    }
  }

  box-node(draw, (12.6, 0.65), (17.45, 2.45),
    tiny[省去减均值与平移项\ 少一次归约省显存带宽],
    bg: white, c: ink, w: 0.75pt)
})
