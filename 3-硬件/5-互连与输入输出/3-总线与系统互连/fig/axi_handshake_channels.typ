// 3.5.3 双向 VALID/READY 防死锁握手、双槽寄存器切片（Skid Buffer）与 AXI4 五通道架构图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左栏 双向握手防死锁铁律与双槽寄存器切片 (0 .. 6.70)
  rect((0, 0.10), (6.70, 6.55), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.35, 6.22), anchor: "center", [*双向握手防死锁铁律与双槽寄存器切片*])

  // 上框 握手与防死锁铁律
  unit(draw, (0.22, 4.82), (2.25, 5.88),
    [*发送源端*\ #tiny[驱动 `VALID`\ 与有效载荷]], new: true)
  unit(draw, (4.45, 4.82), (6.48, 5.88),
    [*接收宿端*\ #tiny[驱动 `READY`\ 指示空槽]], bg: okcol.lighten(90%), c: okcol)

  line((2.25, 5.56), (4.45, 5.56), stroke: 0.85pt + accent, mark: arrow(accent))
  content((3.35, 5.75), anchor: "center", tiny(text(fill: accent)[`VALID` + `DATA`]))
  line((4.45, 5.10), (2.25, 5.10), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((3.35, 4.90), anchor: "center", tiny(text(fill: okcol)[`READY` 反压]))

  unit(draw, (0.22, 3.42), (6.48, 4.60),
    [*双向握手成拍与防组合死锁铁律*\ #tiny[`VALID` 严禁在组合逻辑上依赖对端 `READY`\ 且 `VALID` 一旦拉高须保持稳定直至握手完成]],
    bg: warn.lighten(92%), c: warn)

  // 下框 双槽 Skid Buffer 切断双向长线 (0.26 .. 3.26)
  rect((0.22, 0.26), (6.48, 3.26), radius: 0.10, fill: white, stroke: 0.85pt + accent)
  content((3.35, 3.00), anchor: "center", small(text(fill: accent)[*双槽寄存器切片（Skid Buffer）切断双向长线*]))

  unit(draw, (0.36, 1.54), (2.26, 2.70),
    [*主输出槽*\ #tiny[`pipe_reg`\ 驱 `m_valid`]], new: true)
  unit(draw, (2.40, 1.54), (4.30, 2.70),
    [*防滑备用槽*\ #tiny[`skid_reg`\ 接反压在途拍]], bg: warn.lighten(92%), c: warn)
  unit(draw, (4.44, 1.54), (6.34, 2.70),
    [*反压触发器*\ #tiny[槽空标志位\ 驱 `s_ready`]], bg: okcol.lighten(90%), c: okcol)

  unit(draw, (0.36, 0.42), (6.34, 1.38),
    tiny[畅通时每拍直通零气泡；下游拉低 `m_ready` 当拍\ 将在途拍滑入备用槽并拉低次拍 `s_ready` 无损反压],
    bg: grey.lighten(40%), c: ink.lighten(30%))

  // 右栏 AMBA AXI4 五通道全双工与乱序事务 ID (6.96 .. 14.20)
  rect((6.96, 0.10), (W, 6.55), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.58, 6.22), anchor: "center", [*AMBA AXI4 五通道全双工与乱序事务标识*])

  unit(draw, (7.18, 1.76), (8.64, 5.88),
    [*AXI4 主口*\ #tiny[CPU 缓存\ 或 DMA\ 并发拍发\ 多笔未决\ 读写事务]],
    bg: white, c: ink)

  unit(draw, (12.52, 1.76), (13.98, 5.88),
    [*AXI4 从口*\ #tiny[多体主存\ 控制器或\ 片上高速\ 暂存阵列]],
    bg: white, c: ink)

  // 五条独立握手通道
  unit(draw, (8.98, 5.18), (12.18, 5.84), tiny[*读地址 `AR`（`ARID` / `ARLEN`）*], new: true)
  line((8.64, 5.51), (8.98, 5.51), stroke: 0.8pt + accent)
  line((12.18, 5.51), (12.52, 5.51), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (8.98, 4.35), (12.18, 5.01), tiny[*读数据 `R`（`RID` / `RLAST`）*], bg: okcol.lighten(90%), c: okcol)
  line((12.52, 4.68), (12.18, 4.68), stroke: 0.8pt + okcol)
  line((8.98, 4.68), (8.64, 4.68), stroke: 0.8pt + okcol, mark: arrow(okcol))

  unit(draw, (8.98, 3.52), (12.18, 4.18), tiny[*写地址 `AW`（`AWID` / `AWSIZE`）*], new: true)
  line((8.64, 3.85), (8.98, 3.85), stroke: 0.8pt + accent)
  line((12.18, 3.85), (12.52, 3.85), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (8.98, 2.69), (12.18, 3.35), tiny[*写数据 `W`（`WSTRB` / `WLAST`）*], new: true)
  line((8.64, 3.02), (8.98, 3.02), stroke: 0.8pt + accent)
  line((12.18, 3.02), (12.52, 3.02), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (8.98, 1.86), (12.18, 2.52), tiny[*写响应 `B`（`BID` / `BRESP`）*], bg: warn.lighten(92%), c: warn)
  line((12.52, 2.19), (12.18, 2.19), stroke: 0.8pt + warn)
  line((8.98, 2.19), (8.64, 2.19), stroke: 0.8pt + warn, mark: arrow(warn))

  // 底部总结框 (宽 6.80, 高 1.30, 3 行)
  unit(draw, (7.18, 0.28), (13.98, 1.58),
    [*突发传输与乱序事务标识规则*\ #tiny[读写全双工并发；同 `AxID` 保序，异 `AxID` 乱序防队头阻塞\ 另配单拍寄存器口 `AXI4-Lite` 与无地址流口 `AXI4-Stream`]],
    bg: white, c: accent)
})
