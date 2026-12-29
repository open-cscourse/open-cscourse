// 仅权重量化 W4A16 中 GPTQ 逐列海森逆误差补偿与 AWQ 显著通道等价缩放对比。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左卡：GPTQ 海森逆逐列误差补偿
  rect((0, 0), (8.20, 6.20), radius: 0.14, fill: slt_bg, stroke: 0.85pt + blue_s)
  content((4.10, 5.72), anchor: "center", small(text(fill: blue_s)[*GPTQ 逐列海森逆误差补偿*]))

  // 权重行示意：6 列格子
  let wy = 3.25
  let cw = 1.12
  let sx = 0.74
  for k in range(6) {
    let fc = if k < 2 { slt_bg } else if k == 2 { org_bg } else { blue_bg }
    let sc = if k < 2 { slt_s } else if k == 2 { org_s } else { blue_s }
    let lbl = if k < 2 { [已定] } else if k == 2 { [$w_j$] } else { [$w_#(k)$] }
    unit(draw, (sx + k * cw, wy), (sx + (k + 1) * cw - 0.08, wy + 1.05),
      tiny[#lbl], bg: fc, c: sc, w: 0.75pt)
  }
  content((sx + 2.5 * cw, wy - 0.32), anchor: "center", tiny[当前列取整产生误差 $w_j - hat(w)_j$])

  // 从列 j (k=2) 指向右侧未量化列 k=3, 4, 5 的弧形误差补偿箭头
  let xj = sx + 2.46 * cw
  for t in (3, 4, 5) {
    let xt = sx + (t + 0.46) * cw
    bezier((xj, wy + 1.08), (xt, wy + 1.08), (xj + 0.25, wy + 1.85), (xt - 0.25, wy + 1.85),
      stroke: 0.85pt + org_s, mark: arrow(org_s))
  }
  content((5.15, 5.10), anchor: "center", tiny(text(fill: org_s)[按 $H^(-1)$ 乔列斯基行解析补偿]))

  unit(draw, (0.45, 0.40), (7.75, 2.25),
    tiny[未量化列更新 $w_k <- w_k - ((w_j - hat(w)_j) / U_(j,j)) U_(j,k)$ \ 在二阶曲率度量下压低整层输出重构误差],
    bg: white, c: blue_s, w: 0.8pt)

  // 右卡：AWQ 激活感知显著通道等价缩放
  let rx = 8.80
  rect((rx, 0), (rx + 8.20, 6.20), radius: 0.14, fill: slt_bg, stroke: 0.85pt + grn_s)
  content((rx + 4.10, 5.72), anchor: "center", small(text(fill: grn_s)[*AWQ 显著权重通道等价缩放*]))

  unit(draw, (rx + 0.48, 3.85), (rx + 3.72, 5.10),
    tiny[*大激活离群通道* \ 输入激活除以 $s_k > 1$], bg: org_bg, c: org_s, w: 0.8pt)

  unit(draw, (rx + 4.48, 3.85), (rx + 7.72, 5.10),
    tiny[*显著权重列（约 1%）* \ 量化前乘以 $s_k > 1$], bg: grn_bg, c: grn_s, w: 0.8pt)

  line((rx + 3.72, 4.48), (rx + 4.48, 4.48), stroke: 0.85pt + grn_s, mark: (start: "stealth", end: "stealth", fill: grn_s, scale: 0.65))

  unit(draw, (rx + 1.25, 2.52), (rx + 6.95, 3.42),
    tiny[全部通道统一执行规整 INT4 分组量化], bg: blue_bg, c: blue_s, w: 0.8pt)
  line((rx + 6.10, 3.85), (rx + 5.20, 3.45), stroke: 0.8pt + grn_s, mark: arrow(grn_s))

  unit(draw, (rx + 0.45, 0.40), (rx + 7.75, 2.25),
    tiny[$(X_k / s_k) dot Q(s_k W_k)$ 令显著列等效误差缩至 $Delta / s_k$ \ 无需混合精度列拆分，保持连续合并访存],
    bg: white, c: grn_s, w: 0.8pt)
})
