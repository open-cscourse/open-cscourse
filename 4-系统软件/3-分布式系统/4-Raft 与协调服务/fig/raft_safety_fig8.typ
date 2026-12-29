#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (6.4, 7.90), radius: 0.16, fill: panel, stroke: 0.75pt + muted.lighten(35%))
  content((3.2, 7.45), anchor: "center", text(weight: "bold", fill: ink)[选举限制投票门槛])

  boxnode(draw, (0.35, 5.10), (6.05, 6.95),
    small[比较末尾日志字典序\ `last_log_term` 优先\ `last_log_idx` 次之],
    bg: accent.lighten(90%), c: accent)

  boxnode(draw, (0.35, 2.75), (6.05, 4.75),
    small[1. 末尾任期更大则授票\ 2. 同任期且不短才授票\ 落后候选人一律拒票],
    bg: white, c: ink)

  boxnode(draw, (0.35, 0.45), (6.05, 2.35),
    small[由多数派交集保证\ 新主含全部已提交日志],
    bg: okcol.lighten(90%), c: okcol)

  rect((6.75, 0), (17.8, 7.90), radius: 0.16, fill: panel, stroke: 0.75pt + muted.lighten(35%))
  content((12.28, 7.45), anchor: "center", text(weight: "bold", fill: ink)[仅直提当前任期日志防覆写])

  boxnode(draw, (7.10, 5.70), (12.10, 6.95),
    small[(a) T2 主 `S1` 写 `(idx=2, T2)`\ 达 `S1, S2` 后崩溃],
    bg: white, c: ink)
  boxnode(draw, (12.45, 5.70), (17.45, 6.95),
    small[(b) T3 `S5` 获 `S3..S5` 票\ 写 `(idx=2, T3)` 断连],
    bg: purple.lighten(92%), c: purple)

  boxnode(draw, (7.10, 4.10), (17.45, 5.30),
    small[(c) T4 `S1` 重当选，把旧日志 `(idx=2, T2)` 复制至 `{S1, S2, S3}`],
    bg: accent.lighten(90%), c: accent)

  line((9.60, 4.10), (9.60, 3.50), stroke: 0.9pt + bad, mark: arrow(bad))
  line((14.95, 4.10), (14.95, 3.50), stroke: 0.9pt + okcol, mark: arrow(okcol))

  boxnode(draw, (7.10, 0.45), (12.10, 3.48),
    small[(d) 违规直提旧日志\ `S5` 在 T5 凭 `T3 > T2`\ 获 4 票覆写 `idx=2`],
    bg: bad.lighten(91%), c: bad)

  boxnode(draw, (12.45, 0.45), (17.45, 3.48),
    small[(e) 当前任期连带提交\ `S1` 追加 `(idx=3, T4)` 过半\ `T4 > T3` 阻止 `S5` 当选],
    bg: okcol.lighten(90%), c: okcol)
})
