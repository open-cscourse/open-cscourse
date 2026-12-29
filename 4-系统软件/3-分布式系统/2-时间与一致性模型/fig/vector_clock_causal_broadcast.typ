#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.3, 4.35), (4.2, 6.65),
    small[A 发原帖 $m_1$\
      递增第 0 维\
      $V = [1, 0, 0]$],
    bg: accent.lighten(92%), c: accent)

  line((4.25, 5.5), (5.05, 5.5), stroke: 0.9pt + accent, mark: arrow(accent))

  card(draw, (5.1, 4.35), (9.3, 6.65),
    small[B 收 $m_1$ 发回帖 $m_2$\
      合并后递增第 1 维\
      $V = [1, 1, 0]$],
    bg: accent.lighten(92%), c: accent)

  card(draw, (9.8, 4.35), (13.3, 6.65),
    small[C 独立发帖 $m_3$\
      递增第 2 维\
      $V = [0, 0, 1]$],
    bg: purple.lighten(92%), c: purple)

  card(draw, (13.7, 4.35), (17.3, 6.65),
    small[$[1,1,0]$ 与 $[0,0,1]$\
      互不逐维小于等于\
      充要判定并发冲突],
    bg: ok.lighten(91%), c: ok)

  line((0.3, 3.85), (17.3, 3.85), stroke: (paint: muted.lighten(35%), thickness: 0.7pt, dash: "dashed"))

  card(draw, (0.3, 0.4), (5.6, 3.35),
    small[1. 回帖 $m_2$ $[1,1,0]$ 先到 C\
      前置维 $m_2[0]=1 > C[0]=0$\
      原帖未到，暂存 `hold_back`],
    bg: bad.lighten(92%), c: bad)

  line((5.65, 1.88), (6.35, 1.88), stroke: 0.9pt + ink, mark: arrow(ink))

  card(draw, (6.4, 0.4), (11.6, 3.35),
    small[2. 原帖 $m_1$ $[1,0,0]$ 抵达 C\
      满足 $m_1[0] = C[0] + 1$\
      交付原帖，升至 $[1,0,0]$],
    bg: accent.lighten(92%), c: accent)

  line((11.65, 1.88), (12.35, 1.88), stroke: 0.9pt + ok, mark: arrow(ok))

  card(draw, (12.4, 0.4), (17.3, 3.35),
    small[3. 扫描解锁挂起队列\
      回帖前置依赖均已追平\
      交付回帖，升至 $[1,1,0]$],
    bg: ok.lighten(91%), c: ok)
})
