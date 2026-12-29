#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.3), (8.8, 6.45), radius: 0.14, fill: panel, stroke: 0.75pt + muted)
  content((4.4, 6.02), anchor: "center", bold[粘连故障激活与敏化传播])

  boxnode(draw, (0.35, 4.45), (1.95, 5.35), small[q0 = 1], bg: white, c: accent)
  boxnode(draw, (0.35, 3.15), (1.95, 4.05), small[q1 = 1], bg: white, c: accent)
  boxnode(draw, (0.35, 1.55), (2.65, 2.45), small[q2 = 0 (敏化)], bg: white, c: okcol)

  line((1.95, 4.90), (2.65, 4.55), stroke: 0.8pt + accent, mark: arrow(accent))
  line((1.95, 3.60), (2.65, 3.95), stroke: 0.8pt + accent, mark: arrow(accent))

  boxnode(draw, (2.65, 3.50), (4.45, 5.00), [#bold[与门]\ #tiny[AND]], bg: accent.lighten(90%), c: accent)

  line((4.45, 4.25), (5.85, 3.40), stroke: 0.95pt + bad, mark: arrow(bad))
  circle((5.05, 3.89), radius: 0.12, fill: bad, stroke: none)
  content((6.35, 4.95), anchor: "center", small(text(fill: bad)[节点粘连 SA0\ 正常 1 / 故障 0]))

  line((2.65, 2.00), (5.85, 2.80), stroke: 0.8pt + okcol, mark: arrow(okcol))

  boxnode(draw, (5.85, 2.40), (7.65, 3.90), [#bold[或门]\ #tiny[OR]], bg: okcol.lighten(90%), c: okcol)

  line((6.75, 2.40), (6.75, 1.75), stroke: 0.9pt + bad, mark: arrow(bad))
  boxnode(draw, (2.15, 0.55), (8.45, 1.75),
    [#small[捕获端 d0：正常 1 / 故障 0（检出）]],
    bg: bad.lighten(92%), c: bad)

  rect((9.2, 0.3), (17.8, 6.45), radius: 0.14, fill: panel, stroke: 0.75pt + muted)
  content((13.5, 6.02), anchor: "center", bold[ATPG 扫描三步与实速双拍])

  boxnode(draw, (9.55, 4.10), (17.45, 5.65),
    [#bold[1. 串行移入 (SE = 1)]\ #small[打 N 拍移位时钟加载向量]],
    bg: white, c: accent)

  boxnode(draw, (9.55, 2.36), (17.45, 3.93),
    [#bold[2. 功能捕获 (SE = 0)]\ #small[单拍测粘连；全速双拍测跳变延迟]],
    bg: warm.lighten(92%), c: warm)

  boxnode(draw, (9.55, 0.55), (17.45, 2.12),
    [#bold[3. 串行移出 (SE = 1)]\ #small[SO 比对响应并流水移入下一向量]],
    bg: okcol.lighten(90%), c: okcol)
})
