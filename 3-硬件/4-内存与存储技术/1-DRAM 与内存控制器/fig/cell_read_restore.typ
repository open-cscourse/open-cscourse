// 1T1C 存储单元电荷共享与感测放大器破坏性读出再生闭环。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左侧：1T1C 电路与折叠位线连接
  rect((0, 0.2), (8.2, 6.6), radius: 0.16, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((4.1, 6.18), anchor: "center", text(fill: accent, weight: "bold")[1T1C 单元与折叠互补位线])

  unit(draw, (0.4, 4.4), (2.7, 5.65),
    small[字线 WL\ 栅极驱动],
    bg: white, c: ink)

  unit(draw, (3.2, 4.4), (5.4, 5.65),
    small[访问管 M\ 沟道开关],
    new: true)

  unit(draw, (5.9, 4.4), (7.85, 5.65),
    small[电容 $C_s$\ 20–30 fF],
    bg: bad.lighten(92%), c: bad)

  line((2.7, 5.02), (3.2, 5.02), stroke: 0.85pt + ink, mark: arrow(ink))
  line((5.4, 5.02), (5.9, 5.02), stroke: 0.85pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.68))

  // 互补位线与灵敏放大器
  line((4.3, 4.4), (4.3, 2.35), stroke: 1.0pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.68))
  line((6.4, 4.0), (6.4, 2.35), stroke: (paint: ink.lighten(25%), thickness: 0.85pt, dash: "dashed"))
  content((2.45, 3.4), anchor: "center", small[位线 BL ($C_("BL") >> C_s$)])
  content((6.55, 4.18), anchor: "center", tiny[参考线 $overline("BL")$ ($V_("DD")/2$)])

  unit(draw, (0.5, 0.55), (7.75, 2.35),
    small[交叉耦合差分灵敏放大器（行缓冲 2–8 KiB）\ 正反馈放大毫伏压差并顺着位线满幅回充 $C_s$],
    new: true, w: 0.9pt)

  // 右侧：三步破坏性读出与再生时间闭环
  rect((8.7, 0.2), (17.6, 6.6), radius: 0.16, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((13.15, 6.18), anchor: "center", text(weight: "bold")[破坏性读出与电荷再生三阶段])

  unit(draw, (9.0, 4.50), (17.3, 5.72),
    small[1. 预充电均衡\ WL 关断，BL 与 $overline("BL")$ 稳定于 $V_("DD") / 2$],
    bg: white, c: ink)

  line((13.15, 4.50), (13.15, 4.08), stroke: 0.85pt + ink, mark: arrow(ink))

  unit(draw, (9.0, 2.55), (17.3, 4.08),
    small[2. 电荷共享（破坏性读出）\ $Delta V = plus.minus frac(C_s, C_s + C_("BL")) dot frac(V_("DD"), 2)$],
    bg: bad.lighten(93%), c: bad)

  line((13.15, 2.55), (13.15, 2.15), stroke: 0.85pt + okcol, mark: arrow(okcol))

  unit(draw, (9.0, 0.55), (17.3, 2.15),
    small[3. 正反馈感测再生\ 拉满至 $V_("DD")$ 或 0 V 锁存并回充 $C_s$],
    bg: okcol.lighten(91%), c: okcol)
})
