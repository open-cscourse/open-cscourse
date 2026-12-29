// 3.5.2 图3：虚拟内存非连续物理页与分散聚集（SG-DMA）描述符表
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (16.4, 5.8), radius: 0.14, fill: grey.lighten(65%), stroke: 0.7pt + ink.lighten(40%))
  content((8.2, 5.45), anchor: "center", small[进程虚拟连续缓冲区经页表离散映射与分散聚集描述符（SGL）单次拼帧])

  // 顶层：虚拟连续缓冲
  content((0.35, 4.62), anchor: "west", tiny[进程虚拟空间\ 连续 12 KiB])
  box_node(draw, (3.10, 4.18), (7.10, 5.06), tiny[VA 页 0\ `0x4000_0000` (4 KiB)], bg: okcol.lighten(90%), c: okcol)
  box_node(draw, (7.30, 4.18), (11.30, 5.06), tiny[VA 页 1\ `0x4000_1000` (4 KiB)], bg: okcol.lighten(90%), c: okcol)
  box_node(draw, (11.50, 4.18), (15.50, 5.06), tiny[VA 页 2\ `0x4000_2000` (4 KiB)], bg: okcol.lighten(90%), c: okcol)

  // 页表交叉映射虚线（无重叠文字）
  content((0.35, 3.60), anchor: "west", tiny(text(fill: bad)[页表离散映射]))
  line((5.10, 4.16), (13.80, 3.24), stroke: (paint: ink, thickness: 0.7pt, dash: "dashed"), mark: arrow(ink))
  line((9.30, 4.16), (4.35, 3.24), stroke: (paint: ink, thickness: 0.7pt, dash: "dashed"), mark: arrow(ink))
  line((13.50, 4.16), (9.10, 3.24), stroke: (paint: ink, thickness: 0.7pt, dash: "dashed"), mark: arrow(ink))

  // 中层：碎片化物理内存
  content((0.35, 2.75), anchor: "west", tiny[DRAM 物理页帧\ 碎片化分布])
  box_node(draw, (3.10, 2.32), (5.60, 3.20), tiny[PA `0x2000`\ 对应 VA 页 1], new: true)
  box_node(draw, (5.80, 2.32), (7.65, 3.20), tiny[他进程\ 占用页], bg: grey, c: ink.lighten(30%))
  box_node(draw, (7.85, 2.32), (10.35, 3.20), tiny[PA `0x7000`\ 对应 VA 页 2], new: true)
  box_node(draw, (10.55, 2.32), (12.40, 3.20), tiny[内核态\ 驻留页], bg: grey, c: ink.lighten(30%))
  box_node(draw, (12.60, 2.32), (15.50, 3.20), tiny[PA `0x9000`\ 对应 VA 页 0], new: true)

  // 底层：主存分散聚集表 SGL 与硬件引擎拼接
  rect((0.35, 0.28), (10.75, 1.92), radius: 0.12, fill: white, stroke: 0.8pt + accent)
  content((5.55, 1.66), anchor: "center", tiny(text(fill: accent)[主存分散聚集描述符表（Scatter-Gather List）]))
  box_node(draw, (0.60, 0.46), (3.75, 1.38), tiny[项 0：`PA 0x9000`\ `Len = 4096`], bg: accent.lighten(92%), c: accent)
  box_node(draw, (3.98, 0.46), (7.13, 1.38), tiny[项 1：`PA 0x2000`\ `Len = 4096`], bg: accent.lighten(92%), c: accent)
  box_node(draw, (7.36, 0.46), (10.50, 1.38), tiny[项 2：`PA 0x7000`\ `Len = 4096, 尾`], bg: accent.lighten(92%), c: accent)

  line((10.78, 1.10), (11.42, 1.10), stroke: 0.9pt + accent, mark: arrow(accent))
  box_node(draw, (11.45, 0.28), (16.05, 1.92),
    tiny[SG-DMA 硬件引擎\ 按表自动跨页读取\ 零拷贝拼成 12 KiB 帧\ 完结仅发 1 次中断],
    bg: okcol.lighten(90%), c: okcol)
})
