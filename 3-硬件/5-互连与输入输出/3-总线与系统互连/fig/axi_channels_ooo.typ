#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：双向握手与双槽切片（0 .. 7.1）
  rect((0, 0), (7.1, 7.8), radius: 0.16, fill: grey, stroke: 0.75pt + ink.lighten(40%))
  content((3.55, 7.38), anchor: "center", [*双向握手与双槽切片*])

  boxnode(draw, (0.35, 5.55), (2.55, 6.80), [源端\ #tiny[驱 `VALID`]], bg: accent.lighten(90%), c: accent)
  boxnode(draw, (4.55, 5.55), (6.75, 6.80), [宿端\ #tiny[驱 `READY`]], bg: okcol.lighten(90%), c: okcol)

  line((2.55, 6.40), (4.55, 6.40), stroke: 0.85pt + accent, mark: arrow(accent))
  content((3.55, 6.66), anchor: "center", tiny(text(fill: accent)[`VALID` + 数据]))
  line((4.55, 5.90), (2.55, 5.90), stroke: 0.85pt + okcol, mark: arrow(okcol))
  content((3.55, 5.64), anchor: "center", tiny(text(fill: okcol)[`READY` 反压]))

  boxnode(draw, (0.35, 3.80), (6.75, 5.15),
    [`VALID` 禁组合依赖 `READY`\ #tiny[拉高后须稳定保持至同高成拍]],
    bg: bad.lighten(92%), c: bad)

  boxnode(draw, (0.35, 1.85), (3.35, 3.40),
    [主输出槽\ #tiny[`pipe_reg`\ 驱 `m_valid`]], bg: white, c: accent)
  boxnode(draw, (3.75, 1.85), (6.75, 3.40),
    [防滑槽\ #tiny[`skid_reg`\ 驱 `s_ready`]], bg: white, c: okcol)

  boxnode(draw, (0.35, 0.35), (6.75, 1.50),
    tiny[切断双向长线，反压在途拍滑入防滑槽], bg: white, c: ink)

  // 右栏：AXI4 五通道分离与乱序突发（7.6 .. 17.5）
  rect((7.6, 0), (17.5, 7.8), radius: 0.16, fill: grey, stroke: 0.75pt + ink.lighten(40%))
  content((12.55, 7.38), anchor: "center", [*AXI4 五通道与乱序交错突发*])

  boxnode(draw, (7.95, 2.05), (9.85, 6.80),
    [AXI4\ 主接口\ #tiny[CPU 核\ 或 DMA]], bg: white, c: ink)

  boxnode(draw, (15.25, 2.05), (17.15, 6.80),
    [AXI4\ 从接口\ #tiny[多体主存\ 控制器]], bg: white, c: ink)

  boxnode(draw, (10.45, 6.02), (14.65, 6.76), tiny[读地址 `AR`（`ARID` / `ARLEN`）], bg: accent.lighten(90%), c: accent)
  line((9.85, 6.39), (10.45, 6.39), stroke: 0.8pt + accent)
  line((14.65, 6.39), (15.25, 6.39), stroke: 0.8pt + accent, mark: arrow(accent))

  boxnode(draw, (10.45, 5.05), (14.65, 5.79), tiny[读数据 `R`（`RID` / `RLAST`）], bg: okcol.lighten(90%), c: okcol)
  line((15.25, 5.42), (14.65, 5.42), stroke: 0.8pt + okcol)
  line((10.45, 5.42), (9.85, 5.42), stroke: 0.8pt + okcol, mark: arrow(okcol))

  boxnode(draw, (10.45, 4.08), (14.65, 4.82), tiny[写地址 `AW`（`AWID` / `AWSIZE`）], bg: accent.lighten(90%), c: accent)
  line((9.85, 4.45), (10.45, 4.45), stroke: 0.8pt + accent)
  line((14.65, 4.45), (15.25, 4.45), stroke: 0.8pt + accent, mark: arrow(accent))

  boxnode(draw, (10.45, 3.11), (14.65, 3.85), tiny[写数据 `W`（`WSTRB` / `WLAST`）], bg: accent.lighten(90%), c: accent)
  line((9.85, 3.48), (10.45, 3.48), stroke: 0.8pt + accent)
  line((14.65, 3.48), (15.25, 3.48), stroke: 0.8pt + accent, mark: arrow(accent))

  boxnode(draw, (10.45, 2.14), (14.65, 2.88), tiny[写响应 `B`（`BID` / `BRESP`）], bg: bad.lighten(92%), c: bad)
  line((15.25, 2.51), (14.65, 2.51), stroke: 0.8pt + bad)
  line((10.45, 2.51), (9.85, 2.51), stroke: 0.8pt + bad, mark: arrow(bad))

  boxnode(draw, (7.95, 0.35), (17.15, 1.75),
    [同 `AxID` 严格保序，异 `AxID` 超车消队头阻塞\ #tiny[`ID=1` 快命中先回 `->` `ID=0` 慢缺失 `->` `ID=0` 保序拍]],
    bg: white, c: accent)
})
