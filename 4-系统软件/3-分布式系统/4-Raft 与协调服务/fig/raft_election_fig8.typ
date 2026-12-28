// 4.3.4 Raft 节点三态选举限制与 Figure 8 旧任期日志提交安全铁律图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.15

  // 左栏 三态转换与选举限制 (0 .. 6.20)
  rect((0, 0.10), (6.20, 6.45), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.10, 6.12), anchor: "center", [*节点三态转换与候选日志选举限制*])

  unit(draw, (0.22, 4.54), (2.02, 5.64),
    tiny[*Follower*\ 被动收请求\ 超时转候选],
    bg: white, c: ink)
  unit(draw, (2.30, 4.54), (4.04, 5.64),
    tiny[*Candidate*\ `term + 1`\ 自投并发拉票],
    bg: accent.lighten(90%), c: accent)
  unit(draw, (4.32, 4.54), (5.98, 5.64),
    tiny[*Leader*\ 定序复日志\ 周期发心跳],
    bg: okcol.lighten(90%), c: okcol)

  line((2.02, 5.22), (2.30, 5.22), stroke: 0.8pt + accent, mark: arrow(accent))
  line((4.04, 5.22), (4.32, 5.22), stroke: 0.8pt + okcol, mark: arrow(okcol))
  line((5.15, 4.54), (5.15, 4.16), (1.12, 4.16), (1.12, 4.54), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"), mark: arrow(warn))
  content((3.12, 3.94), anchor: "center", tiny(text(fill: warn)[见更高任期 `T' > currentTerm` 退回 Follower]))

  unit(draw, (0.22, 2.24), (5.98, 3.66),
    tiny[*选举限制（保领导者完备性）*\
      按 `(lastLogTerm, lastLogIndex)` 比较\
      候选末尾任期更大，或同任期且不短才授票\
      新当选主节点必含此前全部已提交日志],
    bg: accent.lighten(92%), c: accent)

  unit(draw, (0.22, 0.30), (5.98, 2.00),
    tiny[*随机选举超时与前驱匹配不变式*\
      `[150, 300] ms` 随机超时打破平票活锁\
      `AppendEntries` 核验前驱索引与任期\
      归纳保证同位置同任期条目及前缀一致],
    bg: white, c: ink)

  // 右栏 Figure 8 旧任期日志幽灵覆盖反例与本任期安全提交 (6.44 .. 14.15)
  rect((6.44, 0.10), (W, 6.45), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.30, 6.12), anchor: "center", [*Figure 8 幽灵覆盖反例与本任期提交铁律*])

  unit(draw, (6.64, 4.80), (10.18, 5.74),
    tiny[*(a) 任期 2*\ 主 `S1` 写 `(idx2, T2)`\ 仅达 `S1, S2` 后崩溃],
    bg: white, c: ink)
  unit(draw, (10.40, 4.80), (13.95, 5.74),
    tiny[*(b) 任期 3*\ `S5` 获 `S3..S5` 票当选\ 本地写 `(idx2, T3)` 断连],
    bg: purple.lighten(92%), c: purple)

  unit(draw, (6.64, 3.52), (13.95, 4.58),
    tiny[*(c) 任期 4* `S1` 重当选并把旧条目 `(idx2, T2)` 复制至 `S3`\
      旧条目虽已存满多数派 `{S1..S3}`，主 `S1` 绝不可直接标记提交],
    bg: accent.lighten(91%), c: accent)

  line((8.41, 3.52), (8.41, 3.12), stroke: 0.85pt + warn, mark: arrow(warn))
  line((12.17, 3.52), (12.17, 3.12), stroke: 0.85pt + okcol, mark: arrow(okcol))

  unit(draw, (6.64, 1.48), (10.18, 3.10),
    tiny[*(d) 违规直提遭覆盖*\
      `S1` 崩溃后 `S5` 在 `T5` 拉票\
      `S5` 末尾 `T3 > S2,S3` 的 `T2`\
      获 `S2..S5` 票覆写 `idx2`],
    bg: warn.lighten(91%), c: warn)

  unit(draw, (10.40, 1.48), (13.95, 3.10),
    tiny[*(e) 本任期条目间接提交*\
      `S1` 追加新日志 `(idx3, T4)`\
      复制到 `{S1..S3}` 多数派\
      `T4 > T3` 封死 `S5` 连带提交],
    bg: okcol.lighten(90%), c: okcol)

  unit(draw, (6.64, 0.30), (13.95, 1.24),
    tiny[*提交安全铁律* 主节点仅按多数派直接提交本任期日志\
      旧任期日志须借后续本任期日志达多数派间接一并提交],
    bg: white, c: warn)
})
