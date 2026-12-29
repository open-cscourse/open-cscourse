// 大语言模型激活离群值在朴素量化、SmoothQuant 通道平滑与哈达玛正交旋转下的三态对比。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *
  let cw = 5.45
  let gap = 0.50

  let draw_bars(x0, y0, heights, spike_idx, base_col, base_s, spike_col, spike_s, lbl) = {
    rect((x0 + 0.30, y0), (x0 + cw - 0.30, y0 + 1.72), radius: 0.10, fill: white, stroke: 0.65pt + slt_s)
    line((x0 + 0.58, y0 + 0.26), (x0 + cw - 0.58, y0 + 0.26), stroke: 0.7pt + ink)
    let bw = 0.44
    let step = 0.68
    let sx = x0 + 0.82
    for k in range(6) {
      let h = heights.at(k)
      let fc = if k == spike_idx { spike_col } else { base_col }
      let sc = if k == spike_idx { spike_s } else { base_s }
      rect((sx + k * step, y0 + 0.26), (sx + k * step + bw, y0 + 0.26 + h),
        fill: fc, stroke: 0.65pt + sc)
    }
    content((x0 + cw / 2, y0 + 1.48), anchor: "center", tiny[#lbl])
  }

  // 面板 1：原始百倍激活尖峰
  let x0 = 0.0
  rect((x0, 0), (x0 + cw, 6.20), radius: 0.14, fill: slt_bg, stroke: 0.85pt + org_s)
  content((x0 + cw / 2, 5.74), anchor: "center", small(text(fill: org_s)[*原始百倍激活尖峰*]))
  draw_bars(x0, 3.65, (0.16, 0.20, 0.92, 0.18, 0.15, 0.19), 2, blue_bg, blue_s, org_bg, org_s, [激活 $X$（固定通道尖峰）])
  draw_bars(x0, 1.72, (0.24, 0.27, 0.22, 0.26, 0.23, 0.25), -1, blue_bg, blue_s, org_bg, org_s, [权重 $W$（各通道平坦）])
  unit(draw, (x0 + 0.30, 0.28), (x0 + cw - 0.30, 1.45),
    tiny[单列尖峰撑大整行步长 \ 常规通道取整后全归零], bg: org_bg, c: org_s, w: 0.75pt)

  // 面板 2：SmoothQuant 对角通道平滑
  let x1 = cw + gap
  rect((x1, 0), (x1 + cw, 6.20), radius: 0.14, fill: slt_bg, stroke: 0.85pt + blue_s)
  content((x1 + cw / 2, 5.74), anchor: "center", small(text(fill: blue_s)[*SmoothQuant 通道平滑*]))
  draw_bars(x1, 3.65, (0.24, 0.28, 0.56, 0.26, 0.22, 0.27), 2, blue_bg, blue_s, grn_bg, grn_s, [平滑激活 $X "diag"(s)^(-1)$])
  draw_bars(x1, 1.72, (0.20, 0.22, 0.56, 0.21, 0.19, 0.21), 2, blue_bg, blue_s, grn_bg, grn_s, [补偿权重 $W "diag"(s)$])
  unit(draw, (x1 + 0.30, 0.28), (x1 + cw - 0.30, 1.45),
    tiny[离线向权重分摊极值 \ 恢复静态 W8A8 精度], bg: blue_bg, c: blue_s, w: 0.75pt)

  // 面板 3：哈达玛正交旋转打散
  let x2 = 2 * (cw + gap)
  rect((x2, 0), (x2 + cw, 6.20), radius: 0.14, fill: slt_bg, stroke: 0.85pt + grn_s)
  content((x2 + cw / 2, 5.74), anchor: "center", small(text(fill: grn_s)[*哈达玛正交旋转打散*]))
  draw_bars(x2, 3.65, (0.38, 0.35, 0.40, 0.37, 0.39, 0.36), -1, grn_bg, grn_s, org_bg, org_s, [旋转激活 $X Q$（尖峰均摊）])
  draw_bars(x2, 1.72, (0.26, 0.28, 0.25, 0.27, 0.24, 0.27), -1, grn_bg, grn_s, org_bg, org_s, [旋转权重 $W Q$（内积恒等）])
  unit(draw, (x2 + 0.30, 0.28), (x2 + cw - 0.30, 1.45),
    tiny[正交阵 $Q Q^top = I$ 均摊能量 \ 支撑超低位 W4A4 与 KV4], bg: grn_bg, c: grn_s, w: 0.75pt)
})
