// 3.4.2 图7：传统块接口双重写放大与分区命名空间 ZNS 顺序追加架构对比。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：传统块接口日志叠日志 (0 .. 8.30)
  rect((0, 0), (8.30, 6.35), radius: 0.14, fill: panel, stroke: 0.8pt + ink)
  content((4.15, 5.95), anchor: "center", [传统块接口“日志叠日志”])

  box_node(draw, (0.35, 4.60), (3.95, 5.45), tiny[短命热日志流], bg: bad.lighten(90%), c: bad)
  box_node(draw, (4.35, 4.60), (7.95, 5.45), tiny[长命冷归并流], bg: accent.lighten(90%), c: accent)

  line((2.15, 4.60), (3.55, 3.95), stroke: 0.8pt + bad, mark: arrow(bad))
  line((6.15, 4.60), (4.75, 3.95), stroke: 0.8pt + accent, mark: arrow(accent))

  box_node(draw, (0.35, 2.85), (7.95, 3.92),
    tiny[LBA 接口 + 黑盒页级 FTL（耗数 GiB DRAM）], bg: white, c: ink)
  line((4.15, 2.85), (4.15, 2.42), stroke: 0.85pt + bad, mark: arrow(bad))

  box_node(draw, (0.35, 0.30), (7.95, 2.40),
    tiny[#text(fill: bad)[冷热混装同一超块] \ 热页失效触发设备 GC 搬移冷页 \ 产生双重写放大与尾延迟抖动],
    bg: bad.lighten(92%), c: bad)

  // 右栏：NVMe ZNS 分区命名空间 (8.75 .. 17.20)
  rect((8.75, 0), (17.20, 6.35), radius: 0.14, fill: panel, stroke: 0.8pt + ink)
  content((12.97, 5.95), anchor: "center", [NVMe ZNS 分区命名空间])

  box_node(draw, (9.10, 4.60), (12.75, 5.45), tiny[短命热数据流], bg: okcol.lighten(90%), c: okcol)
  box_node(draw, (13.20, 4.60), (16.85, 5.45), tiny[长命冷数据流], bg: accent.lighten(90%), c: accent)

  line((10.92, 4.60), (10.92, 4.02), stroke: 0.85pt + okcol, mark: arrow(okcol))
  line((15.02, 4.60), (15.02, 4.02), stroke: 0.85pt + accent, mark: arrow(accent))

  box_node(draw, (9.10, 2.35), (12.75, 4.00),
    tiny[分区 0（对齐超块） \ 写指针纯顺序追加 \ 整区过期显式重置],
    bg: white, c: okcol)
  box_node(draw, (13.20, 2.35), (16.85, 4.00),
    tiny[分区 1（对齐超块） \ 冷流独立顺序追加 \ 零跨流碎片混杂],
    bg: white, c: accent)

  box_node(draw, (9.10, 0.30), (16.85, 1.98),
    tiny[#text(fill: okcol)[免除设备 GC 与大页表 DRAM] \ 仅保留分区级映射，设备 $"WAF" = 1.0$],
    bg: okcol.lighten(90%), c: okcol)
})
