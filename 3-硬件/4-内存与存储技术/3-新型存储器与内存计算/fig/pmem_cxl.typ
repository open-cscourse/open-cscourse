// 持久内存易失缓存崩溃一致性协议与 CXL.mem 内存池化解聚架构。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左栏 持久内存崩溃一致性 (0 .. 6.90)
  rect((0, 0), (6.90, 6.20), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.45, 5.90), anchor: "center", text(fill: accent)[*持久内存易失缓存陷阱与持久化顺序*])

  unit(draw, (0.30, 4.70), (6.60, 5.55),
    align(center)[*处理器核心与易失 SRAM 缓存（L1 / L2 / LLC）*\
      #tiny[常规 `store` 仅写易失缓存，硬件替换策略会按任意乱序后台驱逐]],
    bg: warn.lighten(92%), c: warn, w: 0.8pt)

  // 左右两条路径对比
  unit(draw, (0.30, 2.55), (3.30, 4.18),
    align(center)[#text(fill: warn)[*无保护乱序驱逐陷阱*]\
      #tiny[先写 `payload` 后写 `valid`\ 若 `valid` 先被驱逐且断电\ 重启读到悬空损坏记录]],
    bg: white, c: warn, w: 0.8pt)

  unit(draw, (3.60, 2.55), (6.60, 4.18),
    align(center)[#text(fill: okcol)[*显式刷回加栅栏协议*]\
      #tiny[写预写撤销日志并 `clwb`\ 执行 `sfence` 保序落盘后\ 再分步刷回数据与标志位]],
    bg: okcol.lighten(92%), c: okcol, w: 0.8pt)

  line((1.80, 4.70), (1.80, 4.18), stroke: 0.8pt + warn, mark: arrow(warn))
  line((5.10, 4.70), (5.10, 4.18), stroke: 0.8pt + okcol, mark: arrow(okcol))
  line((1.80, 2.55), (1.80, 1.95), stroke: 0.8pt + warn, mark: arrow(warn))
  line((5.10, 2.55), (5.10, 1.95), stroke: 0.8pt + okcol, mark: arrow(okcol))

  unit(draw, (0.30, 0.25), (6.60, 1.95),
    align(center)[*ADR 掉电保护持久化域与非易失持久内存介质*\
      #tiny[内存控制器写挂起队列配备保持电容，断电瞬间自动排空入介质\ 一旦数据跨越 `clwb` 加 `sfence` 进入 ADR 域即具备崩溃持久性]],
    new: true, w: 0.85pt)

  // 右栏 CXL 内存池化解聚 (7.20 .. 14.20)
  rect((7.20, 0), (W, 6.20), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.70, 5.90), anchor: "center", text(fill: accent)[*基于 CXL.mem 的跨节点内存池化解聚*])

  // 三个计算主机节点
  let hosts = (
    (7.42, [计算主机甲\ 本地 DDR5 满载]),
    (9.68, [计算主机乙\ 算力满但内存闲]),
    (11.94, [计算主机丙\ 大内存突发负载]),
  )
  for (hx, htxt) in hosts {
    unit(draw, (hx, 4.55), (hx + 2.04, 5.52), tiny[#htxt], bg: white, c: ink, w: 0.75pt)
    line((hx + 1.02, 4.55), (hx + 1.02, 3.82), stroke: 0.8pt + accent, mark: (start: "stealth", end: "stealth", fill: accent, scale: 0.65))
  }

  unit(draw, (7.42, 2.82), (13.98, 3.82),
    align(center)[*CXL 高速互连交换机（运行 `CXL.mem` 缓存行语义协议）*\
      #tiny[主机以 64 B 粒度 `load/store` 直接编址访问，免除微秒级网络软件栈]],
    new: true, w: 0.85pt)

  // 共享内存池
  unit(draw, (7.42, 1.48), (10.55, 2.40),
    tiny[*共享内存池模块组 A*\ 按需弹性借给主机甲与丙], bg: okcol.lighten(90%), c: okcol, w: 0.8pt)
  unit(draw, (10.85, 1.48), (13.98, 2.40),
    tiny[*共享内存池模块组 B*\ 异构挂载 DDR5 或持久内存], bg: okcol.lighten(90%), c: okcol, w: 0.8pt)
  line((8.98, 2.82), (8.98, 2.40), stroke: 0.8pt + okcol, mark: arrow(okcol))
  line((12.41, 2.82), (12.41, 2.40), stroke: 0.8pt + okcol, mark: arrow(okcol))

  unit(draw, (7.42, 0.25), (13.98, 1.25),
    align(center)[*消除单机内存搁浅与百纳秒延迟分层掩蔽*\
      #tiny[本地直连 DDR5 约 90 ns，经 CXL 交换池化约 180 至 280 ns\ 暴露为零核 NUMA 节点配合冷热页调度，回收集群搁浅内存]],
    bg: white, c: ink, w: 0.8pt)
})
