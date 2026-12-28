// 4.3.1 网络超时二义性三种不可区分现场与分布式故障模型谱系图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 左栏 客户端超时二义性 (0 .. 8.15)
  rect((0, 0.10), (8.15, 6.15), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((4.08, 5.84), anchor: "center", [*客户端超时未获响应时的三种不可区分真相*])

  // 情况一 去程丢失或执行前宕机 (4.30 .. 5.46)
  unit(draw, (0.22, 4.32), (1.72, 5.46), tiny[*客户端*\ 计时超时\ 无响应], bg: white, c: ink)
  line((1.72, 5.06), (3.15, 5.06), stroke: 0.85pt + warn, mark: arrow(warn))
  content((2.43, 5.27), anchor: "center", tiny(text(fill: warn)[去程丢包]))
  content((3.35, 5.06), anchor: "center", text(fill: warn, weight: "bold")[×])
  unit(draw, (3.65, 4.32), (7.93, 5.46),
    tiny[*真相 A 请求未达或执行前崩溃*\
      服务端状态未改（执行 `0` 次）\
      此时安全重传可弥补瞬时丢包],
    bg: accent.lighten(90%), c: accent)

  // 情况二 已执行完但回包丢失或随后崩溃 (2.86 .. 4.02)
  unit(draw, (0.22, 2.86), (1.72, 4.02), tiny[*客户端*\ 计时超时\ 无响应], bg: white, c: ink)
  line((1.72, 3.68), (3.65, 3.68), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((3.65, 3.18), (2.35, 3.18), stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
  content((2.15, 3.18), anchor: "center", text(fill: warn, weight: "bold")[×])
  unit(draw, (3.65, 2.86), (7.93, 4.02),
    tiny[*真相 B 已执行完但回包丢失*\
      持久状态已变更（执行 `1` 次）\
      重传非幂等操作将引发重复扣款],
    bg: warn.lighten(91%), c: warn)

  // 情况三 远端 GC 停顿或队列延迟 (1.40 .. 2.56)
  unit(draw, (0.22, 1.40), (1.72, 2.56), tiny[*客户端*\ 计时超时\ 无响应], bg: white, c: ink)
  line((1.72, 2.20), (3.65, 2.20), stroke: 0.85pt + accent, mark: arrow(accent))
  line((3.65, 1.72), (1.72, 1.72), stroke: (paint: purple, thickness: 0.85pt, dash: "dashed"), mark: arrow(purple))
  content((2.68, 1.52), anchor: "center", tiny(text(fill: purple)[迟到响应]))
  unit(draw, (3.65, 1.40), (7.93, 2.56),
    tiny[*真相 C 远端 GC 停顿或慢排队*\
      请求仍在执行或回包尚在半途\
      过早重传会叠加负载诱发雪崩],
    bg: purple.lighten(92%), c: purple)

  unit(draw, (0.22, 0.26), (7.93, 1.16),
    tiny[*核心推论* 异步网络下调用方仅观测到相同的超时表象\
      绝无可能单凭传输层区分远端处于真相 A、B 抑或 C],
    bg: white, c: warn)

  // 右栏 故障模型谱系 (8.42 .. 14.18)
  rect((8.42, 0.10), (W, 6.15), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((11.30, 5.84), anchor: "center", [*分布式节点故障模型包含谱系*])

  // 外层 Byzantine
  rect((8.64, 0.30), (13.96, 5.48), radius: 0.12, fill: warn.lighten(93%), stroke: 0.9pt + warn)
  content((11.30, 5.16), anchor: "center", tiny(text(fill: warn)[*拜占庭任意故障（Byzantine）*]))
  content((11.30, 4.66), anchor: "center", tiny[位翻转、缺陷或恶意节点伪造矛盾报文\ 需密码学与 $3f+1$ 共识（第 4.3.10 节）])

  // 中层 Crash-Recovery
  rect((8.90, 0.54), (13.70, 4.22), radius: 0.10, fill: accent.lighten(91%), stroke: 0.9pt + accent)
  content((11.30, 3.90), anchor: "center", tiny(text(fill: accent)[*崩溃恢复（Crash-Recovery）*]))
  content((11.30, 3.32), anchor: "center", tiny[节点断电停机并在稍后重启重新入网\ 易失内存清零，靠预写日志恢复状态\ （第 4.3.3 至 4.3.6 节核心模型）])

  // 内层 Crash-Stop
  unit(draw, (9.16, 0.80), (13.44, 2.58),
    tiny[*崩溃停止（Crash-Stop）*\
      故障前守约，一旦宕机永久静默\
      异步网络下难与极慢节点区分\
      同步网络有界超时可检测停机],
    bg: okcol.lighten(90%), c: okcol, w: 0.9pt)
})
