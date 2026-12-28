// 1T1C 存储单元电荷共享恢复闭环与多级分层阵列结构及地址映射对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.2

  // 左栏：1T1C 单元物理机制与三步读出恢复闭环
  rect((0, 0.15), (6.65, 6.20), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((3.32, 5.86), anchor: "center", text(fill: accent)[*1T1C 存储单元电荷共享与恢复闭环*])

  // 简明电路拓扑框图
  unit(draw, (0.28, 4.55), (2.25, 5.45),
    tiny[*字线 `WL`*\ 行译码器驱动\ 开启整行晶体管],
    bg: white, c: ink, w: 0.78pt)

  unit(draw, (2.65, 4.55), (4.40, 5.45),
    tiny[*访问管 `M`*\ 导通后连接\ 电容与位线],
    new: true, w: 0.8pt)

  unit(draw, (4.80, 4.55), (6.38, 5.45),
    tiny[*电容 $C_s$*\ 约 `25 fF`\ 存满为 `1` 空为 `0`],
    bg: warn.lighten(92%), c: warn, w: 0.8pt)

  line((2.25, 5.00), (2.65, 5.00), stroke: 0.8pt + ink, mark: arrow(ink))
  line((4.40, 5.00), (4.80, 5.00), stroke: 0.8pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.68))

  // 位线与灵敏放大器
  line((3.52, 4.55), (3.52, 3.85), stroke: 1.0pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.68))
  content((4.95, 4.20), anchor: "center", tiny[位线 `BL`（$C_("BL") >> C_s$）])

  unit(draw, (0.28, 2.82), (6.38, 3.88),
    tiny[*差分灵敏放大器阵列（兼作行缓冲 Row Buffer）*\ 感测毫伏级压差 $Delta V$，锁存整行并满幅回写 $C_s$],
    new: true, w: 0.85pt)

  // 三步闭环说明
  unit(draw, (0.28, 1.60), (2.18, 2.58),
    tiny[*1. 预充电态*\ 位线均衡至\ $V_("DD") / 2$ 待命],
    bg: white, c: ink, w: 0.75pt)

  unit(draw, (2.38, 1.60), (4.28, 2.58),
    tiny[*2. 电荷共享*\ `WL` 抬高导通\ 原电荷被破坏],
    bg: warn.lighten(93%), c: warn, w: 0.75pt)

  unit(draw, (4.48, 1.60), (6.38, 2.58),
    tiny[*3. 放大写回*\ 拉至 `0` 或 $V_("DD")$\ 恢复电容电压],
    bg: okcol.lighten(91%), c: okcol, w: 0.75pt)

  line((2.18, 2.09), (2.38, 2.09), stroke: 0.75pt + ink, mark: arrow(ink))
  line((4.28, 2.09), (4.48, 2.09), stroke: 0.75pt + ink, mark: arrow(ink))

  unit(draw, (0.28, 0.35), (6.38, 1.38),
    tiny[*压差摆幅*，$Delta V approx frac(C_s, C_s + C_("BL")) dot frac(V_("DD"), 2)$\ 仅数十毫伏，破坏性读出后必须满幅回写恢复],
    bg: white, c: ink, w: 0.75pt)

  // 右栏：多级并行阵列结构与物理地址映射对比
  rect((6.90, 0.15), (14.00, 6.20), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((10.45, 5.86), anchor: "center", [*DRAM 多级并行层次与物理地址映射*])

  unit(draw, (7.15, 4.92), (13.75, 5.55),
    tiny[*通道（Channel）*，独立命令地址与数据总线并行],
    bg: white, c: ink, w: 0.78pt)

  unit(draw, (7.15, 4.10), (13.75, 4.73),
    tiny[*内存列（Rank）*，共享通道并由多芯片锁步拼出位宽],
    bg: white, c: ink, w: 0.78pt)

  unit(draw, (7.15, 3.28), (13.75, 3.91),
    tiny[*体组与存储体（Bank Group / Bank）*，独立行缓冲并发],
    new: true, w: 0.82pt)

  unit(draw, (7.15, 2.46), (13.75, 3.09),
    tiny[*子阵列（Subarray）*，切短局部字线与位线降寄生电容],
    bg: white, c: accent, w: 0.78pt)

  line((10.45, 4.92), (10.45, 4.73), stroke: 0.75pt + ink, mark: arrow(ink))
  line((10.45, 4.10), (10.45, 3.91), stroke: 0.75pt + ink, mark: arrow(ink))
  line((10.45, 3.28), (10.45, 3.09), stroke: 0.75pt + ink, mark: arrow(ink))

  // 地址映射对比
  content((10.45, 2.20), anchor: "center", tiny(text(fill: accent)[*物理地址位域切分权衡（由高比特至低比特）*]))

  unit(draw, (7.15, 1.32), (13.75, 1.98),
    tiny[*行连续映射*，`[ 行 Row | 体 Bank | 列 Col | 偏移 ]`\ 单线程顺序流连续命中同一行缓冲，跨体并行度偏低],
    bg: white, c: ink, w: 0.75pt)

  unit(draw, (7.15, 0.35), (13.75, 1.12),
    tiny[*缓存行交错*，`[ 行 Row | 列 Col | 体 Bank | 偏移 ]`\ 相邻 `64 B` 散列至不同存储体，兼具多体并行与行命中],
    bg: okcol.lighten(92%), c: okcol, w: 0.8pt)
})
