#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 3.3), (4.4, 6.7), radius: 0.16, fill: accent.lighten(91%), stroke: 0.85pt + accent)
  rect((2.2, 1.7), (6.6, 5.1), radius: 0.16, fill: purple.lighten(92%), stroke: 0.85pt + purple)

  content((2.0, 6.3), anchor: "center", small(text(fill: accent)[旧多数派 $Q_1$ 选定 $v_0$]))
  content((4.6, 2.1), anchor: "center", small(text(fill: purple)[新轮次多数派 $Q_2$]))

  boxnode(draw, (0.25, 4.6), (1.85, 5.7), small[`A0`, `A1`], bg: white, c: accent)
  boxnode(draw, (2.45, 3.65), (4.15, 4.8), small[见证 `A2`\ 交集节点], bg: okcol.lighten(88%), c: okcol, w: 1.0pt)
  boxnode(draw, (4.75, 2.6), (6.35, 3.65), small[`A3`, `A4`], bg: white, c: purple)

  boxnode(draw, (0.0, 0.2), (6.6, 1.45),
    small[$N = 2f + 1 = 5$，$|Q_1 inter Q_2| >= 1$],
    bg: muted, c: ink)

  boxnode(draw, (7.1, 4.85), (17.2, 6.75),
    small[阶段一 `Prepare(n)`：若 $n >$ `promised_n` 则刷新承诺\ 拒绝 $< n$ 旧包并回传 `(accepted_n, accepted_v)`],
    bg: accent.lighten(90%), c: accent)

  boxnode(draw, (7.1, 2.50), (17.2, 4.40),
    small[P2c 安全不变式：收齐多数派承诺后若含历史记录\ 提议者必须沿用 `accepted_n` 最高的值 $v_0$],
    bg: okcol.lighten(90%), c: okcol)

  boxnode(draw, (7.1, 0.15), (17.2, 2.05),
    small[阶段二 `Accept(n, v0)`：核验 $n >=$ `promised_n` 后落盘\ 集齐多数派确认即全局永久锁定决议值 $v_0$],
    bg: white, c: ink)

  line((12.15, 4.85), (12.15, 4.40), stroke: 0.85pt + accent, mark: arrow(accent))
  line((12.15, 2.50), (12.15, 2.05), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((4.15, 4.22), (6.8, 4.22), (6.8, 3.45), (7.1, 3.45), stroke: 0.85pt + okcol, mark: arrow(okcol))
})
