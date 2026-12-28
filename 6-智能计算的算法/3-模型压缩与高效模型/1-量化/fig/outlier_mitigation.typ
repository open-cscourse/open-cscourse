// 大语言模型激活固定通道离群值导致朴素量化崩塌，以及经 SmoothQuant 通道缩放迁移与哈达玛正交旋转打散前后的三态对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let cw = 4.48
  let gap = 0.35
  let W = 3 * cw + 2 * gap  // 14.14 cm

  let headers = (
    ([*一、原始激活尖峰（朴素量化）*], warn, warn.lighten(95%)),
    ([*二、SmoothQuant 通道平滑*], accent, accent.lighten(96%)),
    ([*三、哈达玛正交旋转打散*], accent, accent.lighten(96%)),
  )

  for i in range(3) {
    let x = i * (cw + gap)
    let (ttl, col, bgc) = headers.at(i)
    rect((x, 0.68), (x + cw, 5.75), radius: 0.12, stroke: 0.85pt + col, fill: bgc)
    content((x + cw / 2, 5.42), anchor: "center", text(fill: col)[#ttl])
  }

  // 辅助画 6 通道柱状图宏
  let draw_bars(x0, y0, heights, spike_idx, base_col, spike_col, label_txt) = {
    rect((x0 + 0.24, y0), (x0 + cw - 0.24, y0 + 1.56), radius: 0.08, fill: white, stroke: 0.65pt + ink.lighten(30%))
    line((x0 + 0.48, y0 + 0.26), (x0 + cw - 0.44, y0 + 0.26), stroke: 0.65pt + ink)
    let bw = 0.36
    let step = 0.56
    let sx = x0 + 0.66
    for k in range(6) {
      let h = heights.at(k)
      let fc = if k == spike_idx { spike_col } else { base_col }
      rect((sx + k * step, y0 + 0.26), (sx + k * step + bw, y0 + 0.26 + h),
        fill: fc, stroke: 0.55pt + ink)
    }
    content((x0 + cw / 2, y0 + 1.38), anchor: "center", tiny[#label_txt])
  }

  // 面板 0：原始激活通道 2 百倍尖峰，权重平坦
  let x0 = 0
  draw_bars(x0, 3.52, (0.14, 0.18, 1.02, 0.15, 0.12, 0.16), 2, accent.lighten(60%), warn.lighten(20%),
    [激活 $X$ 各特征通道幅值（百倍尖峰）])
  draw_bars(x0, 1.82, (0.22, 0.25, 0.20, 0.24, 0.21, 0.23), -1, accent.lighten(45%), warn,
    [权重 $W$ 各特征通道幅值（分布平坦）])
  unit(draw, (x0 + 0.24, 0.85), (x0 + cw - 0.24, 1.68),
    tiny[单通道尖峰将激活步长撑大百倍\ 其余正常通道在 `W8A8` 下全部归零],
    bg: white, c: warn, w: 0.75pt)

  // 面板 1：SmoothQuant 通道缩放迁移 (X diag(s)^-1)(diag(s) W^T)
  let x1 = 1 * (cw + gap)
  draw_bars(x1, 3.52, (0.22, 0.26, 0.52, 0.24, 0.20, 0.25), 2, accent.lighten(60%), gold.lighten(30%),
    [平滑后激活 $tilde(X) = X "diag"(s)^(-1)$])
  draw_bars(x1, 1.82, (0.18, 0.20, 0.52, 0.19, 0.17, 0.19), 2, accent.lighten(45%), gold.lighten(30%),
    [补偿放大权重 $tilde(W) = W "diag"(s)$])
  unit(draw, (x1 + 0.24, 0.85), (x1 + cw - 0.24, 1.68),
    tiny[按极值几何平均离线迁移量化难度\ 恢复静态 `W8A8` 精度，但 `W4A4` 仍受限],
    bg: white, c: accent, w: 0.75pt)

  // 面板 2：哈达玛正交旋转 (X H)(H^T W^T), H H^T = I
  let x2 = 2 * (cw + gap)
  draw_bars(x2, 3.52, (0.34, 0.31, 0.36, 0.33, 0.35, 0.32), -1, accent.lighten(40%), warn,
    [正交旋转激活 $X H$（尖峰能量均摊）])
  draw_bars(x2, 1.82, (0.24, 0.26, 0.23, 0.25, 0.22, 0.25), -1, accent.lighten(40%), warn,
    [同步旋转权重 $W H$（保持内积不变）])
  unit(draw, (x2 + 0.24, 0.85), (x2 + cw - 0.24, 1.68),
    tiny[利用 $H H^top = I$ 将尖峰打散至全通道\ 支撑超低比特 `W4A4` 与键值缓存量化],
    bg: white, c: accent, w: 0.75pt)

  content((W / 2, 0.22), anchor: "center",
    small[保持矩阵乘积代数恒等的通道对角缩放或正交旋转，可在不改模型语义的前提下消除激活尖峰])
})
