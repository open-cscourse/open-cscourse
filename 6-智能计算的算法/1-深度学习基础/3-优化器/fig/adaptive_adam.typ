#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left panel: AdaGrad vs RMSProp second-moment evolution (0..7.5, 0..6.5)
  rect((0, 0), (7.5, 6.5), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content((3.75, 6.02), anchor: "center", small[*二阶梯度平方统计演进*])

  unit(draw, (0.40, 3.38), (7.10, 5.45),
    align(center)[#text(fill: bad)[*AdaGrad 全局历史累加*] \ #v(2pt)
      #tiny[$r_t = r_(t - 1) + g_t dot.o g_t$ \ 分母单调递增致后期步幅过早停滞]],
    bg: bad.lighten(94%), c: bad, w: 0.75pt)

  line((3.75, 3.38), (3.75, 2.72), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (0.40, 0.45), (7.10, 2.72),
    align(center)[#text(fill: accent)[*RMSProp 指数滑动窗口*] \ #v(2pt)
      #tiny[$v_t = beta_2 v_(t - 1) + (1 - beta_2) g_t dot.o g_t$ \ 仅统计近 $(1 - beta_2)^(-1)$ 步局部曲率尺度]],
    new: true, w: 0.8pt)

  // Right panel: Adam dual-moment fusion and zero-bias correction (8.0..17.4, 0..6.5)
  let x2 = 8.0
  rect((x2, 0), (17.4, 6.5), radius: 0.14, fill: white, stroke: 0.8pt + ink)
  content((x2 + 4.70, 6.02), anchor: "center", small[*Adam 双矩零偏置校正与自适应步长*])

  unit(draw, (8.38, 2.65), (10.22, 4.15),
    tiny[*当前梯度* \ $g_t$], bg: grey, c: ink, w: 0.75pt)

  // Branches to first and second moment
  line((10.22, 3.72), (10.88, 4.55), stroke: 0.8pt + ink, mark: arrow(ink))
  line((10.22, 3.08), (10.88, 2.25), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (10.88, 3.75), (14.42, 5.38),
    tiny[*一阶动量与偏置校正* \ $hat(m)_t = m_t / (1 - beta_1^t)$],
    bg: white, c: ink, w: 0.75pt)

  unit(draw, (10.88, 1.42), (14.42, 3.05),
    tiny[#text(fill: accent)[*二阶矩与偏置校正*] \ $hat(v)_t = v_t / (1 - beta_2^t)$],
    new: true, w: 0.8pt)

  line((14.42, 4.55), (14.95, 3.85), stroke: 0.8pt + ink, mark: arrow(ink))
  line((14.42, 2.25), (14.95, 2.95), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (14.95, 2.15), (17.05, 4.65),
    tiny[#text(fill: ok_col)[*重缩放步进*] \ #v(2pt) $- eta hat(m)_t / (sqrt(hat(v)_t) + epsilon)$],
    bg: ok_col.lighten(92%), c: ok_col, w: 0.8pt)

  unit(draw, (8.38, 0.35), (17.05, 1.12),
    tiny[校正零初值低估偏差，按梯度信噪比逐坐标对齐有效步幅],
    bg: grey, c: ink.lighten(30%), w: 0.65pt)
})
