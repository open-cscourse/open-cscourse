#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：PBFT 全互连网格
  rect((0.0, 0.0), (5.3, 6.5), radius: 0.16, fill: soft, stroke: 0.7pt + grey)
  content((2.65, 6.05), [PBFT 全互连 $O(N^2)$])

  card(draw, (0.45, 4.35), (2.25, 5.25), [$R_0$], bg: white, c: bad)
  card(draw, (3.05, 4.35), (4.85, 5.25), [$R_1$], bg: white, c: bad)
  card(draw, (0.45, 2.25), (2.25, 3.15), [$R_2$], bg: white, c: bad)
  card(draw, (3.05, 2.25), (4.85, 3.15), [$R_3$], bg: white, c: bad)

  line((2.25, 4.80), (3.05, 4.80), stroke: 0.75pt + bad, mark: (start: "stealth", end: "stealth", fill: bad, scale: 0.55))
  line((2.25, 2.70), (3.05, 2.70), stroke: 0.75pt + bad, mark: (start: "stealth", end: "stealth", fill: bad, scale: 0.55))
  line((1.35, 4.35), (1.35, 3.15), stroke: 0.75pt + bad, mark: (start: "stealth", end: "stealth", fill: bad, scale: 0.55))
  line((3.95, 4.35), (3.95, 3.15), stroke: 0.75pt + bad, mark: (start: "stealth", end: "stealth", fill: bad, scale: 0.55))
  line((2.15, 4.35), (3.15, 3.15), stroke: 0.75pt + bad, mark: (start: "stealth", end: "stealth", fill: bad, scale: 0.55))
  line((3.15, 4.35), (2.15, 3.15), stroke: 0.75pt + bad, mark: (start: "stealth", end: "stealth", fill: bad, scale: 0.55))

  card(draw, (0.35, 0.35), (4.95, 1.65),
    [#tiny[每轮产生 $N(N - 1)$ 条报文]\ #tiny[百节点级验签带宽迅速饱和]],
    bg: bad.lighten(92%), c: bad)

  // 中栏：HotStuff 星型门限聚合
  rect((5.7, 0.0), (11.7, 6.5), radius: 0.16, fill: soft, stroke: 0.7pt + grey)
  content((8.70, 6.05), [HotStuff 星型门限聚合 $O(N)$])

  card(draw, (6.05, 3.10), (8.65, 4.65),
    [#small[主节点 $R_0$]\ #tiny[合成定长证书 QC]],
    bg: accent.lighten(90%), c: accent)

  card(draw, (9.55, 4.65), (11.35, 5.45), [备份 $R_1$], bg: white, c: okc)
  card(draw, (9.55, 3.45), (11.35, 4.25), [备份 $R_2$], bg: white, c: okc)
  card(draw, (9.55, 2.25), (11.35, 3.05), [备份 $R_3$], bg: white, c: okc)

  line((9.55, 5.05), (8.65, 4.20), stroke: 0.8pt + okc, mark: (start: "stealth", end: "stealth", fill: okc, scale: 0.58))
  line((9.55, 3.85), (8.65, 3.85), stroke: 0.8pt + okc, mark: (start: "stealth", end: "stealth", fill: okc, scale: 0.58))
  line((9.55, 2.65), (8.65, 3.50), stroke: 0.8pt + okc, mark: (start: "stealth", end: "stealth", fill: okc, scale: 0.58))

  card(draw, (6.05, 0.35), (11.35, 1.65),
    [#tiny[上行单发部分签名，下行广播定长 QC]\ #tiny[常态与换主通信双双降至线性 $O(N)$]],
    bg: okc.lighten(91%), c: okc)

  // 右栏：三阶段区块流水线
  rect((12.1, 0.0), (17.8, 6.5), radius: 0.16, fill: soft, stroke: 0.7pt + grey)
  content((14.95, 6.05), [链式三阶段 QC 流水线])

  card(draw, (12.55, 4.60), (17.35, 5.45), [#small[区块 $B$（锁定提交）]], bg: purp.lighten(90%), c: purp)
  card(draw, (12.55, 3.35), (17.35, 4.20), [#small[区块 $B + 1$（携 $"QC"_B$）]], bg: accent.lighten(90%), c: accent)
  card(draw, (12.55, 2.10), (17.35, 2.95), [#small[区块 $B + 2$（携 $"QC"_(B + 1)$）]], bg: white, c: accent)

  line((14.95, 3.35), (14.95, 4.60), stroke: 0.85pt + purp, mark: arrow(purp))
  line((14.95, 2.95), (14.95, 3.35), stroke: 0.85pt + accent, mark: arrow(accent))

  card(draw, (12.45, 0.35), (17.45, 1.65),
    [#tiny[准备、预提交、提交搭载于连续区块]\ #tiny[每轮新提案顺带推进前序区块终局]],
    bg: purp.lighten(92%), c: purp)
})
