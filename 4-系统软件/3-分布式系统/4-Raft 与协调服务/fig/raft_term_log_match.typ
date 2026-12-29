#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 5.15), (17.6, 8.05), radius: 0.16, fill: panel, stroke: 0.75pt + muted.lighten(35%))
  content((8.8, 7.65), anchor: "center", text(weight: "bold", fill: ink)[单调递增任期号充当集群全局逻辑时钟])

  boxnode(draw, (0.6, 5.65), (4.6, 7.10), small[任期 1\ 选举 + 正常复制], bg: okcol.lighten(90%), c: okcol)
  boxnode(draw, (5.0, 5.65), (8.4, 7.10), small[任期 2\ 平票无主结束], bg: bad.lighten(91%), c: bad)
  boxnode(draw, (8.8, 5.65), (13.0, 7.10), small[任期 3\ 新主连续执政], bg: accent.lighten(90%), c: accent)
  boxnode(draw, (13.4, 5.65), (17.0, 7.10), small[任期 4\ 高任期压制旧主], bg: purple.lighten(92%), c: purple)

  line((0.6, 5.38), (17.0, 5.38), stroke: 0.85pt + ink, mark: arrow(ink))

  rect((0, 0), (17.6, 4.80), radius: 0.16, fill: panel, stroke: 0.75pt + muted.lighten(35%))
  content((8.8, 4.40), anchor: "center", text(weight: "bold", fill: ink)[前驱一致性检查与日志匹配前缀归纳不变式])

  boxnode(draw, (0.6, 2.85), (3.5, 3.85), small[领导者 (T3)], bg: accent.lighten(90%), c: accent)
  boxnode(draw, (0.6, 1.35), (3.5, 2.35), small[追随者日志], bg: white, c: ink)

  let terms_l = ("T1", "T1", "T2", "T2", "T3", "T3")
  for i in range(6) {
    let x0 = 3.9 + i * 2.15
    let is_prev = (i == 3)
    let is_new = (i >= 4)
    let bgc = if is_prev { okcol.lighten(88%) } else if is_new { accent.lighten(88%) } else { white }
    let cc = if is_prev { okcol } else if is_new { accent } else { ink }
    boxnode(draw, (x0, 2.85), (x0 + 1.95, 3.85), small[索引 #(i + 1)\ #(terms_l.at(i))], bg: bgc, c: cc)
  }

  let terms_f = ("T1", "T1", "T2", "T2", "T1 冲突")
  for i in range(5) {
    let x0 = 3.9 + i * 2.15
    let is_prev = (i == 3)
    let is_bad = (i == 4)
    let bgc = if is_prev { okcol.lighten(88%) } else if is_bad { bad.lighten(90%) } else { white }
    let cc = if is_prev { okcol } else if is_bad { bad } else { ink }
    boxnode(draw, (x0, 1.35), (x0 + 1.95, 2.35), small[索引 #(i + 1)\ #(terms_f.at(i))], bg: bgc, c: cc)
  }

  line((3.9, 0.92), (12.3, 0.92), stroke: 0.9pt + okcol)
  content((8.1, 0.48), anchor: "center", small(text(fill: okcol)[`prev_idx=4, prev_term=2` 核验吻合，前缀 1..4 逐条一致]))

  line((13.47, 2.85), (13.47, 2.35), stroke: 0.95pt + bad, mark: arrow(bad))
  content((14.65, 0.48), anchor: "center", small(text(fill: bad)[截断未提交冲突并覆写 T3]))
})
