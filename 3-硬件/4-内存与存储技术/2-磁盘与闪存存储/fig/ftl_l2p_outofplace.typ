// 3.4.2 图5：闪存转换层 FTL 页级映射 L2P、异地追加更新与主机 TRIM 标死废页。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.00, 6.35), radius: 0.14, fill: panel, stroke: 0.8pt + ink)
  content((8.50, 5.95), anchor: "center", [FTL 页级映射 L2P、异地追加更新与主机 TRIM 协同])

  // 左：主机操作与 L2P 页级映射表
  box_node(draw, (0.35, 4.45), (5.20, 5.45),
    tiny[主机覆写 LBA 0 \ 并下发 TRIM(LBA 2)], bg: white, c: accent)
  line((2.77, 4.45), (2.77, 4.02), stroke: 0.85pt + accent, mark: arrow(accent))

  rect((0.35, 1.55), (5.20, 4.00), radius: 0.10, fill: white, stroke: 0.8pt + accent)
  content((2.77, 3.68), anchor: "center", small(text(fill: accent)[板载 DRAM 页级映射表 L2P]))
  box_node(draw, (0.60, 2.92), (4.95, 3.42), tiny[LBA 0  $arrow$  B1, P1（改指新页）], bg: accent.lighten(90%), c: accent)
  box_node(draw, (0.60, 2.32), (4.95, 2.82), tiny[LBA 1  $arrow$  B0, P2（保持有效）], bg: okcol.lighten(90%), c: okcol)
  box_node(draw, (0.60, 1.72), (4.95, 2.22), tiny[LBA 2  $arrow$  空（TRIM 已解绑）], bg: grey, c: ink.lighten(35%))

  // 中：已写满旧块 B0
  rect((5.85, 1.55), (11.05, 5.45), radius: 0.10, fill: white, stroke: 0.8pt + bad)
  content((8.45, 5.12), anchor: "center", small(text(fill: bad)[已封闭物理块 B0]))
  box_node(draw, (6.15, 4.20), (10.75, 4.78), tiny[P0：旧 LBA 0（覆写后标失效）], bg: grey, c: ink.lighten(35%))
  box_node(draw, (6.15, 3.42), (10.75, 4.00), tiny[P1：历史旧页（已失效）], bg: grey, c: ink.lighten(35%))
  box_node(draw, (6.15, 2.64), (10.75, 3.22), tiny[P2：LBA 1（当前有效数据）], bg: okcol.lighten(88%), c: okcol)
  box_node(draw, (6.15, 1.82), (10.75, 2.44), tiny[P3：旧 LBA 2（TRIM 标失效）], bg: bad.lighten(90%), c: bad)

  // 右：当前活跃块 B1
  rect((11.70, 1.55), (16.65, 5.45), radius: 0.10, fill: white, stroke: 0.8pt + accent)
  content((14.17, 5.12), anchor: "center", small(text(fill: accent)[当前活跃空闲块 B1]))
  box_node(draw, (12.00, 4.20), (16.35, 4.78), tiny[P0：在用有效页], bg: okcol.lighten(88%), c: okcol)
  box_node(draw, (12.00, 3.42), (16.35, 4.00), tiny[P1：新 LBA 0（异地顺序追加）], bg: accent.lighten(90%), c: accent)
  box_node(draw, (12.00, 2.64), (16.35, 3.22), tiny[P2：空白空闲页（写指针处）], bg: white, c: ink.lighten(45%))
  box_node(draw, (12.00, 1.82), (16.35, 2.44), tiny[P3：空白空闲页], bg: white, c: ink.lighten(45%))

  // 指针连线
  line((4.95, 3.17), (12.00, 3.71), stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"), mark: arrow(accent))

  // 底栏总结
  box_node(draw, (0.35, 0.28), (16.65, 1.25),
    tiny[覆写仅在活跃块写指针处追加新页并更新 L2P；删文件下发 TRIM 立即作废死页，省去垃圾回收冤枉搬移],
    bg: white, c: ink)
})
