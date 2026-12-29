#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  let yA = 5.3
  let yB = 3.3
  let yC = 1.3

  content((0.8, yA), anchor: "center", [节点 A])
  content((0.8, yB), anchor: "center", [节点 B])
  content((0.8, yC), anchor: "center", [节点 C])

  line((1.7, yA), (10.5, yA), stroke: 0.9pt + ink, mark: arrow(ink))
  line((1.7, yB), (10.5, yB), stroke: 0.9pt + ink, mark: arrow(ink))
  line((1.7, yC), (10.5, yC), stroke: 0.9pt + ink, mark: arrow(ink))

  circle((2.8, yA), radius: 0.11, fill: accent, stroke: none)
  card(draw, (1.7, 5.72), (4.4, 6.62), small[$a$ 发原帖 $L=1$], bg: accent.lighten(92%), c: accent)

  line((2.9, yA - 0.1), (5.5, yB + 0.12), stroke: 0.9pt + accent, mark: arrow(accent))
  circle((5.6, yB), radius: 0.11, fill: accent, stroke: none)
  card(draw, (4.1, 2.02), (7.2, 2.92), small[$b$ 收帖回复 $L=2$], bg: accent.lighten(92%), c: accent)

  line((5.7, yB + 0.1), (8.4, yA - 0.12), stroke: 0.9pt + ok, mark: arrow(ok))
  circle((8.5, yA), radius: 0.11, fill: ok, stroke: none)
  card(draw, (7.1, 5.72), (10.2, 6.62), small[$d$ 收回复 $L=3$], bg: ok.lighten(91%), c: ok)

  circle((3.7, yC), radius: 0.11, fill: purple, stroke: none)
  card(draw, (2.1, 0.05), (5.4, 0.95), small[$c$ 独立写入 $L=1$], bg: purple.lighten(92%), c: purple)

  card(draw, (11.1, 3.65), (17.2, 6.55),
    small[单向因果蕴含成立\
      $a -> b -> d$\
      $L(a)=1 < L(b)=2 < L(d)=3$\
      消除因果链顺序颠倒],
    bg: ok.lighten(91%), c: ok)

  card(draw, (11.1, 0.35), (17.2, 3.25),
    small[逆命题不成立（盲区）\
      虽有 $L(c)=1 < L(b)=2$\
      但 C 与 B 无消息交互\
      真实关系为并发 $c parallel b$],
    bg: bad.lighten(92%), c: bad)
})
