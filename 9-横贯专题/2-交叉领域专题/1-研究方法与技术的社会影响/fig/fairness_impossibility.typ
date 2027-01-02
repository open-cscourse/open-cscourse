// 算法公平性判据权衡与 Chouldechova 不可兼得定理
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上半部分：三项统计公平性判据与代数约束
  rect((0, 3.65), (17.6, 7.95), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 7.5), anchor: "center", text(fill: accent)[三类统计公平性判据与基础率不等下的不可兼得约束])

  boxnode(draw, (0.4, 5.5), (5.8, 7.05),
    small(text(fill: blue)[统计均等 (DP)\ $Pr(hat(Y)=1|A) = Pr(hat(Y)=1|B)$]),
    bg: blue_bg, c: blue)

  boxnode(draw, (6.1, 5.5), (11.5, 7.05),
    small(text(fill: green)[预测校准性 (Calibration)\ $"PPV"_A = "PPV"_B$（预测同可信）]),
    bg: green_bg, c: green)

  boxnode(draw, (11.8, 5.5), (17.2, 7.05),
    small(text(fill: orange)[均等赔率 (Equalized Odds)\ $"FPR"_A = "FPR"_B$ 且 $"FNR"_A = "FNR"_B$]),
    bg: orange_bg, c: orange)

  boxnode(draw, (1.6, 3.95), (16.0, 5.15),
    small(text(fill: redc)[Chouldechova 恒等式：$"FPR"_g = pi_g / (1 - pi_g) dot (1 - "PPV"_g) / "PPV"_g dot (1 - "FNR"_g)$（$pi_A != pi_B$ 时后两项不可兼得）]),
    bg: red_bg, c: redc)

  // 下半部分：数值实例对比（PPV=0.75, FNR=0.28 时 FPR 分化 3 倍）
  rect((0, 0), (17.6, 3.25), radius: 0.14, fill: white, stroke: 0.75pt + border)
  content((8.8, 2.82), anchor: "center", small[数值核验：保持两组 $"PPV"=0.75$ 且 $"FNR"=0.28$ 相等，无辜者误报率相差三倍])

  content((0.45, 1.92), anchor: "west", small[群体 A ($pi_A = 0.50$)])
  boxnode(draw, (4.3, 1.52), (13.9, 2.32), small(text(fill: redc)[假阳性率 $"FPR"_A = 120 / 500 = 0.24$]), bg: red_bg, c: redc)
  content((14.25, 1.92), anchor: "west", tiny(text(fill: redc)[误伤概率 $3 times$]))

  content((0.45, 0.78), anchor: "west", small[群体 B ($pi_B = 0.25$)])
  boxnode(draw, (4.3, 0.38), (7.5, 1.18), small(text(fill: green)[$"FPR"_B = 0.08$]), bg: green_bg, c: green)
  content((7.85, 0.78), anchor: "west", tiny(text(fill: slate)[$60 / 750$（两组 $"FPR"$ 差值达 $0.16$）]))
})
