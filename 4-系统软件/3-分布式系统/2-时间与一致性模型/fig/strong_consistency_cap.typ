// 4.3.2 线性一致性对比顺序一致性实时区间图以及 CAP 与 PACELC 权衡图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 左栏 线性一致性对比顺序一致性 (0 .. 7.45)
  rect((0, 0.10), (7.45, 6.25), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.72, 5.94), anchor: "center", [*线性一致性与顺序一致性的实时边界辨析*])

  // 子框一 线性一致执行 (0.20 .. 7.25)
  rect((0.20, 3.30), (7.25, 5.60), radius: 0.10, fill: white, stroke: 0.75pt + okcol)
  content((3.72, 5.38), anchor: "center", tiny(text(fill: okcol)[*合法线性一致历史（初值 `x=0`，顶边红点为瞬时生效点）*]))

  // C1 W(x,1) [1.15 .. 3.10], 生效点置于矩形上边沿不遮字
  content((0.62, 4.86), anchor: "center", tiny[*C1*])
  rect((1.15, 4.68), (3.10, 5.04), radius: 0.06, fill: accent.lighten(88%), stroke: 0.75pt + accent)
  content((2.12, 4.86), anchor: "center", tiny[`W(x,1)`])
  circle((2.45, 5.04), radius: 0.07, fill: warn, stroke: none)

  content((0.62, 4.24), anchor: "center", tiny[*C2*])
  rect((2.10, 4.06), (4.35, 4.42), radius: 0.06, fill: okcol.lighten(88%), stroke: 0.75pt + okcol)
  content((3.22, 4.24), anchor: "center", tiny[`R(x) -> 1`])
  circle((3.75, 4.42), radius: 0.07, fill: warn, stroke: none)

  content((0.62, 3.64), anchor: "center", tiny[*C3*])
  rect((4.55, 3.46), (7.05, 3.82), radius: 0.06, fill: okcol.lighten(88%), stroke: 0.75pt + okcol)
  content((5.80, 3.64), anchor: "center", tiny[`R(x) -> 1` 必见新值])
  circle((5.10, 3.82), radius: 0.07, fill: warn, stroke: none)

  // 虚线标注实时先后分界
  line((3.10, 5.08), (3.10, 3.38), stroke: (paint: warn, thickness: 0.7pt, dash: "dashed"))
  content((5.25, 4.86), anchor: "center", tiny(text(fill: warn)[前写返回后新读必见新值]))

  // 子框二 满足顺序一致但违背线性一致 (0.20 .. 7.25)
  rect((0.20, 0.28), (7.25, 3.10), radius: 0.10, fill: white, stroke: 0.75pt + warn)
  content((3.72, 2.86), anchor: "center", tiny(text(fill: warn)[*满足顺序一致但违背线性一致（违反跨机实时新鲜度）*]))

  content((0.62, 2.34), anchor: "center", tiny[*C1*])
  rect((1.15, 2.16), (3.05, 2.52), radius: 0.06, fill: accent.lighten(88%), stroke: 0.75pt + accent)
  content((2.10, 2.34), anchor: "center", tiny[`W(x,1)` 已返回])

  line((3.55, 2.58), (3.55, 1.42), stroke: (paint: warn, thickness: 0.75pt, dash: "dashed"))
  content((3.55, 1.24), anchor: "center", tiny(text(fill: warn)[真实墙上时间严格早于右侧新调用]))

  content((0.62, 1.74), anchor: "center", tiny[*C2*])
  rect((4.05, 1.56), (6.85, 1.92), radius: 0.06, fill: warn.lighten(90%), stroke: 0.75pt + warn)
  content((5.45, 1.74), anchor: "center", tiny[`R(x) -> 0` 读到旧值])

  content((3.72, 0.68), anchor: "center",
    tiny[*违背线性一致* `W(x,1)` 返回后新读不得再见旧值 `0`\
      *满足顺序一致* 省去跨机实时钟，重排为 `C2读0 -> C1写1`])

  // 右栏 CAP 分区抉择与 PACELC 常态延迟权衡 (7.72 .. 14.18)
  rect((7.72, 0.10), (W, 6.25), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((10.95, 5.94), anchor: "center", [*CAP 分区取舍与 PACELC 常态权衡*])

  // 顶部网络分区示意 R1 <-X-> R2
  unit(draw, (7.92, 4.64), (10.12, 5.54), tiny[*副本 R1*\ 新写入 `W(x,1)`], new: true)
  unit(draw, (11.78, 4.64), (13.98, 5.54), tiny[*副本 R2*\ 暂留旧值 `x=0`], bg: white, c: ink)
  line((10.15, 5.09), (11.75, 5.09), stroke: (paint: warn, thickness: 1.0pt, dash: "dashed"))
  content((10.95, 5.30), anchor: "center", tiny(text(fill: warn)[*分区中断 P*]))
  content((10.95, 4.84), anchor: "center", tiny(text(fill: warn)[同步报文阻断]))

  // 两条分支 CP vs AP
  line((9.37, 4.64), (9.37, 4.10), stroke: 0.85pt + accent, mark: arrow(accent))
  line((12.53, 4.64), (12.53, 4.10), stroke: 0.85pt + purple, mark: arrow(purple))

  unit(draw, (7.92, 2.02), (10.82, 4.08),
    tiny[*CP 强线性一致*\
      失联侧 R2 拒绝读写\
      或阻塞等待分区愈合\
      *守住实时新鲜度契约*\
      牺牲少数派无阻塞可用\
      典型 `Raft / etcd`],
    new: true)

  unit(draw, (11.08, 2.02), (13.98, 4.08),
    tiny[*AP 无阻塞高可用*\
      两侧副本均即刻响应\
      允许 R2 暂返旧值并发写\
      *守住全节点持续可服务*\
      退守因果或最终一致性\
      典型 `Dynamo / Riak`],
    bg: purple.lighten(92%), c: purple)

  // 底部 PACELC 扩展框
  unit(draw, (7.92, 0.28), (13.98, 1.82),
    tiny[*PACELC 揭示无分区常态（Else）下的延迟权衡*\
      即便网络无分区，强一致（`EC`）仍须跨副本多数派同步\
      承受高往返延迟；追求本地极低延迟（`EL`）须异步复制],
    bg: okcol.lighten(90%), c: okcol)
})
