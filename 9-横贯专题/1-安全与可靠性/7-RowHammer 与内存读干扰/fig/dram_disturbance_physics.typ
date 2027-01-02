// DRAM 1T1C 子阵列字线高频开关诱发跨行读干扰与电容失荷机理
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (9.6, 7.6), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((4.8, 7.18), anchor: "center", text(fill: accent)[1T1C 子阵列跨行字线耦合])

  line((3.0, 1.80), (3.0, 6.55), stroke: 0.85pt + slate)
  line((6.6, 1.80), (6.6, 6.55), stroke: 0.85pt + slate)
  content((3.0, 6.75), anchor: "center", tiny(text(fill: slate)[BL]))
  content((6.6, 6.75), anchor: "center", tiny(text(fill: slate)[BL]))

  boxnode(draw, (0.4, 5.30), (9.2, 6.25),
    small(text(fill: redc)[攻击行 WL($R-1$)：`ACT`/`PRE` 跳变 $0 <-> V_"PP"$]),
    bg: red_bg, c: redc)

  line((2.4, 5.26), (2.4, 4.68), stroke: 0.9pt + orange, mark: arrow(orange))
  line((4.8, 5.26), (4.8, 4.68), stroke: 0.9pt + orange, mark: arrow(orange))
  line((7.2, 5.26), (7.2, 4.68), stroke: 0.9pt + orange, mark: arrow(orange))
  content((4.8, 4.97), anchor: "center", tiny(text(fill: orange)[电容耦合 / 桥接漏电 / 载流子注入]))

  boxnode(draw, (0.4, 3.60), (9.2, 4.62),
    small(text(fill: blue)[受害行 WL($R$)（关断态）：电容加速失荷]),
    bg: blue_bg, c: blue)

  line((2.4, 2.98), (2.4, 3.56), stroke: 0.9pt + orange, mark: arrow(orange))
  line((4.8, 2.98), (4.8, 3.56), stroke: 0.9pt + orange, mark: arrow(orange))
  line((7.2, 2.98), (7.2, 3.56), stroke: 0.9pt + orange, mark: arrow(orange))

  boxnode(draw, (0.4, 1.95), (9.2, 2.92),
    small(text(fill: redc)[攻击行 WL($R+1$)：同体交替激活，双侧叠加]),
    bg: red_bg, c: redc)

  boxnode(draw, (0.4, 0.35), (9.2, 1.40),
    small(text(fill: accent)[行缓冲器（读出放大器）：读出、回写与复位]),
    bg: white, c: accent)

  rect((10.1, 0), (17.6, 7.6), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((13.85, 7.18), anchor: "center", text(fill: accent)[窗口 $t_"REFW"$ 内电容电压衰减])

  line((11.0, 2.05), (17.0, 2.05), stroke: 0.85pt + ink, mark: arrow(ink))
  line((11.0, 2.05), (11.0, 6.45), stroke: 0.85pt + ink, mark: arrow(ink))
  content((11.3, 6.42), anchor: "west", tiny[电压])
  content((16.9, 1.72), anchor: "east", tiny[时间 $t$])

  line((11.0, 3.90), (16.7, 3.90), stroke: (paint: orange, thickness: 0.85pt, dash: "dashed"))
  content((11.2, 4.18), anchor: "west", tiny(text(fill: orange)[阈值 $V_"th"$]))

  line((16.1, 2.05), (16.1, 6.2), stroke: (paint: slate, thickness: 0.75pt, dash: "dotted"))
  content((16.1, 1.72), anchor: "center", tiny(text(fill: slate)[$t_"REFW"$]))

  line((11.0, 5.85), (13.5, 5.55), (16.1, 5.10), stroke: 1.3pt + green)
  content((14.6, 5.75), anchor: "center", tiny(text(fill: green)[自然漏电（安全）]))

  line((11.0, 5.85), (12.2, 5.15), (13.4, 4.45), (14.6, 3.60), (15.8, 2.75), stroke: 1.4pt + redc)
  circle((14.22, 3.90), radius: 0.11, fill: redc, stroke: none)
  content((13.35, 3.05), anchor: "center", tiny(text(fill: redc)[激活超 $N_"RH"$\ 跌穿 $V_"th"$ 翻位]))

  boxnode(draw, (10.5, 0.35), (17.2, 1.30),
    tiny(text(fill: ink)[周期刷新前累计激活跨过 $N_"RH"$ 即翻位]),
    bg: orange_bg, c: orange)
})
