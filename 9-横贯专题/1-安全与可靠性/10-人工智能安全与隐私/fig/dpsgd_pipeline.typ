// 差分隐私随机梯度下降（DP-SGD）裁剪、加噪与 RDP 隐私会计闭环
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.0), (17.6, 7.0), radius: 0.14, fill: slate_bg, stroke: 0.75pt + green)
  content((8.8, 6.55), anchor: "center", text(fill: green)[差分隐私随机梯度下降（DP-SGD）单步算子与矩会计闭环])

  // 主流程 4 个环节
  boxnode(draw, (0.4, 3.55), (3.7, 5.75),
    tiny(text(fill: blue)[1. 泊松子采样\ 采样率 $q = B / N$\ 抽微批 $cal(B)_t$]),
    bg: blue_bg, c: blue)
  line((3.7, 4.65), (4.3, 4.65), stroke: 0.9pt + blue, mark: arrow(blue))

  boxnode(draw, (4.3, 3.55), (9.1, 5.75),
    tiny(text(fill: orange)[2. 逐样本 $ell_2$ 裁剪\ $tilde(g)_i = g_i / max(1, norm(g_i)_2 / C)$\ 封顶敏感度 $Delta_2 <= C$]),
    bg: orange_bg, c: orange)
  line((9.1, 4.65), (9.7, 4.65), stroke: 0.9pt + orange, mark: arrow(orange))

  boxnode(draw, (9.7, 3.55), (13.6, 5.75),
    tiny(text(fill: green)[3. 求和加校准噪声\ $S + cal(N)(0, sigma^2 C^2 I_d)$\ 等效方差随 $B^2$ 衰减]),
    bg: green_bg, c: green)
  line((13.6, 4.65), (14.2, 4.65), stroke: 0.9pt + green, mark: arrow(green))

  boxnode(draw, (14.2, 3.55), (17.2, 5.75),
    tiny(text(fill: purple)[4. 批平均更新\ $theta_(t+1) = theta_t - eta hat(g)_t$\ 后处理不变性]),
    bg: purple_bg, c: purple)

  // 下方：RDP 矩会计与参数权衡条
  line((2.05, 3.55), (2.05, 2.55), stroke: 0.85pt + slate, mark: arrow(slate))
  line((11.65, 3.55), (11.65, 2.55), stroke: 0.85pt + slate, mark: arrow(slate))

  boxnode(draw, (0.4, 0.45), (10.5, 2.55),
    tiny(text(fill: ink)[瑞利差分隐私（RDP）矩会计核算 $T$ 步累积预算\ $epsilon = min_(alpha >= 2) (T dot rho(alpha) + ln(1 / delta) / (alpha - 1))$\ $q=0.01, T=1000, delta=10^(-5)$：$sigma = 0.8 -> 4.35, 1.2 -> 1.77, 2.0 -> 0.86$]),
    bg: white, c: slate)

  boxnode(draw, (10.9, 0.45), (17.2, 2.55),
    tiny(text(fill: redc)[工程防错与显存优化\ 严禁先求批均值再裁剪\ 公开预训练 + 私有 LoRA\ 幽灵裁剪省逐样本显存]),
    bg: red_bg, c: redc)
})
