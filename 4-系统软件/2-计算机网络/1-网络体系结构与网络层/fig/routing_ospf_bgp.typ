// 路由器数据与控制平面分离、域内 OSPF/ECMP 与域间 BGP 策略选路图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 左栏：数据平面与控制平面分离 + 域内 OSPF 与 ECMP
  rect((0, 0.10), (6.95, 6.25), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(60%))
  content((3.47, 5.92), anchor: "center", [*控制与数据平面分离及域内 OSPF 与 ECMP*])

  unit(draw, (0.28, 4.30), (6.68, 5.55),
    tiny[*控制平面（主控 CPU，毫秒至秒级路由收敛）*\
      域内洪泛链路状态 LSA，运行 Dijkstra 最短路算法\
      计算下一跳集合并向下刷写硬件转发表（FIB）],
    bg: white, c: accent, w: 0.82pt)

  line((3.47, 4.30), (3.47, 3.76), stroke: 0.9pt + accent, mark: arrow(accent))
  content((3.62, 4.03), anchor: "west", tiny(text(fill: accent)[下发转发表 FIB]))

  unit(draw, (0.28, 2.40), (6.68, 3.72),
    tiny[*数据平面（交换芯片，纳秒至微秒级线速转发）*\
      解析首部并递减 TTL -> 硬件前缀查 FIB -> 送出端口],
    new: true, w: 0.88pt)

  unit(draw, (0.28, 0.30), (2.25, 2.10),
    tiny[*叶路由器 R1*\ 两条等开销路径\ 五元组哈希分流],
    bg: white, c: ink, w: 0.75pt)

  unit(draw, (2.75, 1.32), (4.50, 2.10),
    tiny[*脊节点 R2*\ 开销 $1 + 1 = 2$],
    new: true, w: 0.75pt)

  unit(draw, (2.75, 0.30), (4.50, 1.08),
    tiny[*脊节点 R3*\ 开销 $1 + 1 = 2$],
    new: true, w: 0.75pt)

  unit(draw, (4.98, 0.30), (6.68, 2.10),
    tiny[*叶路由器 R4*\ 同流固定走同路\ 多流聚合满带宽],
    bg: white, c: accent, w: 0.75pt)

  line((2.28, 1.62), (2.72, 1.71), stroke: 0.8pt + accent, mark: arrow(accent))
  line((2.28, 0.80), (2.72, 0.69), stroke: 0.8pt + accent, mark: arrow(accent))
  line((4.53, 1.71), (4.95, 1.52), stroke: 0.8pt + accent, mark: arrow(accent))
  line((4.53, 0.69), (4.95, 0.88), stroke: 0.8pt + accent, mark: arrow(accent))

  // 右栏：域间 BGP-4 AS_PATH 防环与商业策略路由
  rect((7.20, 0.10), (W, 6.25), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((10.70, 5.92), anchor: "center", text(fill: accent)[*域间 BGP-4 路径防环与商业策略选路*])

  unit(draw, (7.45, 4.40), (9.95, 5.52),
    tiny[*AS 100（源本网）*\ 评估去往前缀\ `198.51.100.0/24`],
    new: true, w: 0.88pt)

  unit(draw, (11.12, 4.40), (13.95, 5.52),
    tiny[*AS 200（付费上游）*\ `AS_PATH [200, 400]`\ 2 跳但需付转接费],
    bg: warn.lighten(92%), c: warn, w: 0.78pt)

  unit(draw, (7.45, 2.88), (10.18, 3.98),
    tiny[*AS 300（免费对等）*\ `[300, 350, 400]`\ 3 跳但结算免费],
    bg: white, c: accent, w: 0.82pt)

  unit(draw, (11.12, 2.88), (13.95, 3.98),
    tiny[*AS 400（目的网）*\ 起源通告前缀\ `198.51.100.0/24`],
    bg: white, c: ink, w: 0.78pt)

  line((11.09, 4.96), (9.98, 4.96), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"), mark: arrow(warn))
  line((12.53, 4.01), (12.53, 4.37), stroke: 0.8pt + warn, mark: arrow(warn))
  line((11.09, 3.43), (10.21, 3.43), stroke: 0.85pt + accent, mark: arrow(accent))
  line((8.75, 4.01), (8.75, 4.37), stroke: 0.95pt + accent, mark: arrow(accent))

  unit(draw, (7.45, 0.30), (13.95, 2.60),
    tiny[*BGP-4 选路准则（商业策略高于单纯 AS 跳数）*\
      1. *`AS_PATH` 防环* 收到含本网号 `100` 的路径立即丢弃\
      2. *`LOCAL_PREF` 优先* 客户 > 免费对等 `150` > 付费上游 `100`\
      3. *结果* 选 `150` 的 3 跳免费对等路，平局时才比跳数长短\
      4. *山谷自由导出* 对等或上游路由绝不免费转告另一上游],
    bg: white, c: ink, w: 0.78pt)
})
