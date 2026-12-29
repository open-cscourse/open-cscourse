#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (6.6, 7.80), radius: 0.16, fill: panel, stroke: 0.75pt + muted.lighten(35%))
  content((3.3, 7.35), anchor: "center", text(weight: "bold", fill: ink)[协调服务控制面原语])

  boxnode(draw, (0.4, 5.25), (6.2, 6.85),
    small[控制面元数据内核\ 托管配置、路由与选主],
    bg: accent.lighten(90%), c: accent)

  boxnode(draw, (0.4, 2.85), (6.2, 4.85),
    small[租约与临时节点\ 主节点提交撤销日志\ 确定性清理失联键],
    bg: okcol.lighten(90%), c: okcol)

  boxnode(draw, (0.4, 0.45), (6.2, 2.45),
    small[单调 `revision` 与 `Watch`\ 按版本号流式推送变更],
    bg: white, c: ink)

  rect((7.0, 0), (17.6, 7.80), radius: 0.16, fill: panel, stroke: 0.75pt + muted.lighten(35%))
  content((12.3, 7.35), anchor: "center", text(weight: "bold", fill: ink)[栅栏令牌防过期进程误写])

  boxnode(draw, (7.4, 4.95), (17.2, 6.85),
    small[1. 客户端 1 获锁 `token = 33`，突发 15 s 停顿\ 2. 10 s 租约超时，客户端 2 获新锁 `token = 34`],
    bg: bad.lighten(91%), c: bad)

  boxnode(draw, (7.4, 2.70), (11.9, 4.45),
    small[客户端 2 携 `(34, V2)`\ 率先正常写入],
    bg: accent.lighten(90%), c: accent)

  line((11.9, 3.58), (12.6, 3.58), stroke: 0.85pt + okcol, mark: arrow(okcol))

  boxnode(draw, (12.6, 2.70), (17.2, 4.45),
    small[下游存储服务端\ 记 `max_token_seen = 34`\ 落盘最新值 `V2`],
    bg: okcol.lighten(90%), c: okcol)

  boxnode(draw, (7.4, 0.45), (11.9, 2.20),
    small[客户端 1 停顿苏醒\ 迟到写 `(33, V1)`],
    bg: bad.lighten(91%), c: bad)

  line((11.9, 1.32), (12.6, 1.32), stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"), mark: arrow(bad))

  boxnode(draw, (12.6, 0.45), (17.2, 2.20),
    small[核验 `33 < 34`\ 拒绝过期写入],
    bg: purple.lighten(92%), c: purple)
})
