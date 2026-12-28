// 4.3.3 链式复制、CRAQ 干净/脏版本分摊强读与跨故障域反亲和副本布局图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.18

  // 左栏 链式复制与 CRAQ 分摊强读机制 (0 .. 7.55)
  rect((0, 0.10), (7.55, 6.20), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((3.77, 5.88), anchor: "center", [*链式复制与 CRAQ 分摊线性一致读*])

  // Head, Mid, Tail 三个节点框 (宽 2.12cm -> 每行严格 <= 7 汉字或 11 字符)
  unit(draw, (0.24, 3.82), (2.36, 5.36),
    tiny[*头节点 Head*\
      接全部写请求\
      `k1=v1` 干净\
      `k2=v4` 脏态],
    new: true)

  unit(draw, (2.71, 3.82), (4.83, 5.36),
    tiny[*中间节点 Mid*\
      逐跳流水转发\
      `k1=v1` 干净\
      `k2=v4` 脏态],
    new: true)

  unit(draw, (5.18, 3.82), (7.30, 5.36),
    tiny[*尾节点 Tail*\
      落盘全局提交\
      `k1=v1` 干净\
      `k2=v4` 干净],
    bg: okcol.lighten(88%), c: okcol)

  // 正向写流水线箭头 + 反向 ACK 虚线箭头
  line((2.38, 4.82), (2.69, 4.82), stroke: 0.85pt + accent, mark: arrow(accent))
  line((4.85, 4.82), (5.16, 4.82), stroke: 0.85pt + accent, mark: arrow(accent))
  line((5.16, 4.26), (4.85, 4.26), stroke: (paint: okcol, thickness: 0.8pt, dash: "dashed"), mark: arrow(okcol))
  line((2.69, 4.26), (2.38, 4.26), stroke: (paint: okcol, thickness: 0.8pt, dash: "dashed"), mark: arrow(okcol))
  content((3.77, 5.56), anchor: "center", tiny(text(fill: accent)[实线为正向写流水传递，虚线为反向提交确认]))

  unit(draw, (0.24, 2.18), (7.30, 3.54),
    tiny[*CRAQ 快路径（读干净键 `k1`）* 任意节点见最新版为干净态\
      直接本地返回 `v1`，强一致读吞吐随副本数 $N$ 线性扩展],
    bg: okcol.lighten(90%), c: okcol)

  unit(draw, (0.24, 0.28), (7.30, 1.94),
    tiny[*CRAQ 慢路径（读在途脏键 `k2`）* 节点见最新版处于脏态\
      向尾节点查最新已提交版本号 `v4` 后返回，严守线性一致性\
      节点崩溃由高可用配置服务摘除断环，邻接节点补齐在途更新],
    bg: purple.lighten(92%), c: purple)

  // 右栏 跨故障域（机架 / 可用区 / 地域）反亲和副本布局 (7.82 .. 14.18)
  rect((7.82, 0.10), (W, 6.20), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(40%))
  content((11.00, 5.88), anchor: "center", [*跨故障域反亲和副本布局权衡*])

  unit(draw, (8.05, 4.28), (13.95, 5.50),
    tiny(text(fill: warn)[*反例 同机架集中放置隐患*\
      多副本同处单台顶置交换机（ToR）或同一配电柜\
      单台交换机断电即引发*相关故障*导致全副本失联]),
    bg: warn.lighten(91%), c: warn)

  // 同城三可用区三个小框 (宽 1.82cm -> 每行 <= 6 汉字)
  unit(draw, (8.05, 2.48), (9.87, 4.02),
    tiny[*可用区 1*\
      独立供电光缆\
      部署*副本 R1*\
      （当前主）],
    bg: okcol.lighten(90%), c: okcol)

  unit(draw, (10.09, 2.48), (11.91, 4.02),
    tiny[*可用区 2*\
      独立供电光缆\
      部署*副本 R2*\
      （同步备）],
    bg: accent.lighten(90%), c: accent)

  unit(draw, (12.13, 2.48), (13.95, 4.02),
    tiny[*可用区 3*\
      独立供电光缆\
      部署*副本 R3*\
      （同步备）],
    bg: accent.lighten(90%), c: accent)

  unit(draw, (8.05, 0.28), (13.95, 2.22),
    tiny[*同城三可用区* 间距数十公里，往返约 `0.5~2 ms`\
      单机房断电仍剩 `2/3` 多数派在线，兼顾低延迟与容灾\
      *跨地域三中心* 间距上千公里，往返达 `30~80 ms`\
      防区域级灾害，但每次提交均须承担广域网往返延迟],
    bg: white, c: ink)
})
