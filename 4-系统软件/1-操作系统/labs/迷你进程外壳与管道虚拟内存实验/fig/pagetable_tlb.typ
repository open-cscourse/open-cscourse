// 图 3：20 位虚拟地址二级页表遍历与组相联 TLB 快慢路径对比。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 顶部：20 位虚拟地址结构
  content((1.4, 5.90), anchor: "center", small[*20 位虚拟地址*])
  unit(draw, (3.0, 5.45), (5.5, 6.35), [*`PDX` (4b)*\ #tiny[一级目录索引]], new: true, w: 0.85pt)
  unit(draw, (5.5, 5.45), (8.0, 6.35), [*`PTX` (4b)*\ #tiny[二级页表索引]], new: true, w: 0.85pt)
  unit(draw, (8.0, 5.45), (11.6, 6.35), [*`Offset` (12b)*\ #tiny[4 KiB 页内偏移]], bg: grey.lighten(30%), c: ink, w: 0.85pt)

  // 中上：TLB 组相联快路径
  unit(draw, (0.3, 3.35), (4.6, 4.55),
    [*组相联 TLB（4 组 × 4 路）*\ #tiny[按 `VPN % 4` 索引，可选 ASID]],
    bg: ok.lighten(90%), c: ok, w: 0.9pt)

  // 中下：二级页表慢路径（L1 -> L2）
  unit(draw, (5.4, 3.35), (8.6, 4.55),
    [*L1 页目录*\ #tiny[16 项，按需分配 L2]],
    bg: white, c: accent, w: 0.85pt)

  unit(draw, (9.4, 3.35), (13.6, 4.55),
    [*L2 页表（PTE）*\ #tiny[`P` / `W` / `COW` / `R` / `D` / `PFN`]],
    bg: white, c: accent, w: 0.85pt)

  // 底部：物理页帧与延迟对比
  unit(draw, (5.4, 1.05), (13.6, 2.25),
    [*物理页帧（`PFN << 12 | Offset`）与数据访存*\ #tiny[TLB 命中：101 ns；未命中二级遍历：301 ns]],
    bg: grey.lighten(40%), c: ink, w: 0.85pt)

  unit(draw, (0.3, 1.05), (4.6, 2.25),
    [*TLB 命中快路径*\ #tiny[跳过 2 次页表内存读，直出 PFN]],
    bg: ok.lighten(93%), c: ok, w: 0.85pt)

  // 连线
  // VPN -> TLB
  line((4.6, 5.45), (2.45, 4.55), stroke: 0.85pt + ok, mark: arrow(ok))
  // PDX -> L1
  line((4.25, 5.45), (6.6, 4.55), stroke: 0.85pt + accent, mark: arrow(accent))
  // PTX -> L2
  line((6.75, 5.45), (10.8, 4.55), stroke: 0.85pt + accent, mark: arrow(accent))

  // TLB 未命中 -> L1
  line((4.6, 3.95), (5.4, 3.95), stroke: 0.85pt + warn, mark: arrow(warn))
  content((5.0, 4.78), anchor: "center", text(fill: warn, size: 7.0pt)[未命中])

  // L1 -> L2
  line((8.6, 3.95), (9.4, 3.95), stroke: 0.85pt + accent, mark: arrow(accent))

  // TLB 命中 -> 快路径框 -> 物理帧
  line((2.45, 3.35), (2.45, 2.25), stroke: 0.85pt + ok, mark: arrow(ok))
  content((1.65, 2.80), anchor: "center", text(fill: ok, size: 7.0pt)[命中])
  line((4.6, 1.65), (5.4, 1.65), stroke: 0.85pt + ok, mark: arrow(ok))

  // L2 -> 物理帧
  line((11.5, 3.35), (11.5, 2.25), stroke: 0.85pt + accent, mark: arrow(accent))
  content((12.55, 2.80), anchor: "center", tiny[回填 TLB])

  // Offset 直通物理地址
  line((11.6, 5.90), (14.1, 5.90), (14.1, 1.65), (13.6, 1.65),
    stroke: (paint: ink, thickness: 0.75pt, dash: "dashed"), mark: arrow(ink))

  content((7.1, 0.42), anchor: "center",
    small[ASID 标记避免上下文切换冲刷 TLB，可显著降低跨进程切换时的二级遍历开销])
})
