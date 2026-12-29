#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0.20), (5.50, 7.05), radius: 0.14, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(25%))
  content((2.75, 6.58), anchor: "center", text(fill: accent)[4 KiB 同子阵列行组])

  box(draw, (0.35, 5.00), (5.15, 6.05), small[输入行 A（电容 $C_s$）], bg: white, c: ink)
  box(draw, (0.35, 3.70), (5.15, 4.75), small[输入行 B（电容 $C_s$）], bg: white, c: ink)
  box(draw, (0.35, 2.40), (5.15, 3.45), small[控制行 C（全 0 或全 1）], bg: accent.lighten(90%), c: accent)
  box(draw, (0.35, 0.65), (5.15, 1.85), small[双触点行 DCC（反相端）], bg: grey, c: ink)

  line((5.50, 4.25), (6.45, 4.25), stroke: 0.95pt + accent, mark: arrow(accent))
  line((5.50, 1.25), (6.45, 1.25), stroke: 0.85pt + ink, mark: arrow(ink))

  box(draw, (6.45, 2.45), (11.65, 6.60),
    small[32768 位线同步电荷共享\ 三行同时激活（TRA）\ 两格为 1 则高于 $V_"DD"/2$\ 放大器锁存多数决结果\ $"MAJ"(A, B, C) = A B + B C + C A$],
    bg: accent.lighten(90%), c: accent)

  box(draw, (6.45, 0.45), (11.65, 1.95),
    small[RowClone 免预充整行拷贝\ 放大器直接覆写目标行],
    bg: white, c: ink)

  line((11.65, 5.20), (12.55, 5.20), stroke: 0.95pt + okcol, mark: arrow(okcol))
  line((11.65, 3.20), (12.55, 3.20), stroke: 0.95pt + okcol, mark: arrow(okcol))
  line((11.65, 1.20), (12.55, 1.20), stroke: 0.85pt + accent, mark: arrow(accent))

  box(draw, (12.55, 4.35), (17.55, 6.40),
    small[C 置 0 得整行按位与 AND\ C 置 1 得整行按位或 OR],
    bg: okcol.lighten(90%), c: okcol)

  box(draw, (12.55, 2.30), (17.55, 3.95),
    small[DCC 引出整行按位非 NOT\ 构成布尔完备并行算子],
    bg: okcol.lighten(90%), c: okcol)

  box(draw, (12.55, 0.45), (17.55, 1.95),
    small[跳过片外 64 位窄通道\ 拷贝提速 11 倍节能 74 倍],
    bg: white, c: accent)
})
