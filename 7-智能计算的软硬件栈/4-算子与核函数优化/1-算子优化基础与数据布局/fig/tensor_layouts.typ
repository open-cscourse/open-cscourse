// 7.4.1 四维特征图 NCHW、NHWC 与分形分块 NC1HWC0 的一维线性内存落位对照图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.92

  let cols = (
    accent.lighten(82%),
    amber.lighten(83%),
    okcol.lighten(83%),
    purple.lighten(84%),
  )
  let bcols = (accent, amber, okcol, purple)

  // 顶部：逻辑张量 (1, 4, 2, 2) 的 4 个 2x2 通道平面 (y: 4.10 .. 5.95)
  rect((0, 4.10), (W, 5.95), radius: 0.10, fill: grey.lighten(60%), stroke: 0.8pt + ink)
  content((0.30, 5.02), anchor: "west",
    align(left)[*逻辑特征图*\ #tiny[$N = 1, C = 4$\ $H = 2, W = 2$\ 共 16 个元素]])

  for c in range(4) {
    let gx = 3.00 + c * 2.70
    content((gx + 0.92, 5.66), anchor: "center", tiny(text(fill: bcols.at(c))[*通道 $c = #c$*]))
    for h in range(2) {
      for w in range(2) {
        let x0 = gx + w * 0.94
        let y0 = 4.92 - h * 0.56
        unit(draw, (x0, y0), (x0 + 0.88, y0 + 0.50),
          micro[$c_#c (#h,#w)$], bg: cols.at(c), c: bcols.at(c), w: 0.75pt)
      }
    }
  }

  // 下方三行一维物理地址条 (地址 0 .. 15)
  let x_start = 2.92
  let cw = 0.678  // 16 * 0.678 = 10.848 -> x_end = 13.768 < 13.92

  content((1.40, 3.74), anchor: "center", tiny[*一维物理偏移地址*])
  for idx in range(16) {
    content((x_start + idx * cw + cw / 2, 3.74), anchor: "center", micro[*#idx*])
  }

  // 1. NCHW 行
  unit(draw, (0, 2.68), (2.76, 3.48),
    align(center)[*`NCHW` 平面排布*\ #micro[同通道空间连续，跨通道隔 4]], bg: white, c: ink, w: 0.8pt)
  for c in range(4) {
    for h in range(2) {
      for w in range(2) {
        let idx = c * 4 + h * 2 + w
        let x0 = x_start + idx * cw
        unit(draw, (x0, 2.74), (x0 + cw - 0.04, 3.42),
          micro[$c_#c$\ $(#h,#w)$], bg: cols.at(c), c: bcols.at(c), w: 0.7pt)
      }
    }
  }

  // 2. NHWC 行
  unit(draw, (0, 1.48), (2.76, 2.28),
    align(center)[*`NHWC` 交错排布*\ #micro[同像素全通道连续，利好点积]], bg: white, c: ink, w: 0.8pt)
  for h in range(2) {
    for w in range(2) {
      for c in range(4) {
        let idx = (h * 2 + w) * 4 + c
        let x0 = x_start + idx * cw
        unit(draw, (x0, 1.54), (x0 + cw - 0.04, 2.22),
          micro[$c_#c$\ $(#h,#w)$], bg: cols.at(c), c: bcols.at(c), w: 0.7pt)
      }
    }
  }

  // 3. NC1HWC0 (C0 = 2) 行
  unit(draw, (0, 0.22), (2.76, 1.08),
    align(center)[*`NC1HWC0` 分形块*\ #micro[$C_1 = 2, C_0 = 2$，兼顾向量与空间]], new: true, w: 0.85pt)
  for c1 in range(2) {
    let g_start = x_start + c1 * 8 * cw
    rect((g_start - 0.02, 0.14), (g_start + 8 * cw - 0.02, 1.16), radius: 0.06, fill: none, stroke: (paint: accent, thickness: 0.75pt, dash: "dashed"))
    for h in range(2) {
      for w in range(2) {
        for c0 in range(2) {
          let c = c1 * 2 + c0
          let idx = c1 * 8 + (h * 2 + w) * 2 + c0
          let x0 = x_start + idx * cw
          unit(draw, (x0, 0.26), (x0 + cw - 0.04, 0.96),
            micro[$c_#c$\ $(#h,#w)$], bg: cols.at(c), c: bcols.at(c), w: 0.7pt)
        }
      }
    }
  }
  content((x_start + 4 * cw, -0.12), anchor: "center", micro(text(fill: accent)[通道组 $c_1 = 0$（每像素紧挨 $C_0 = 2$ 个通道）]))
  content((x_start + 12 * cw, -0.12), anchor: "center", micro(text(fill: accent)[通道组 $c_1 = 1$（定长微块对齐硬件矩阵单元）]))
})
