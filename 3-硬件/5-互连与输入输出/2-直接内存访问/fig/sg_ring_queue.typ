// 3.5.2 分散聚集（SG-DMA）描述符表与无锁提交队列/完成队列（SQ/CQ）双环交互图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *

  // 左栏：虚拟连续页对物理离散页与 SGL 聚合 (0 .. 6.80)
  rect((0, 0), (6.80, 6.05), radius: 0.12, fill: grey.lighten(60%), stroke: 0.7pt + ink.lighten(40%))
  content((3.40, 5.76), anchor: "center", small[*虚拟连续缓冲与分散聚集（SG-DMA）*])

  content((3.40, 5.38), anchor: "center", tiny[用户态 `malloc(12 KiB)` 虚拟地址连续的三页缓冲])
  unit(draw, (0.32, 4.62), (2.32, 5.18), tiny[*VA 页 0*\ `0x4000_0000`], bg: okcol.lighten(90%), c: okcol)
  unit(draw, (2.40, 4.62), (4.40, 5.18), tiny[*VA 页 1*\ `0x4000_1000`], bg: okcol.lighten(90%), c: okcol)
  unit(draw, (4.48, 4.62), (6.48, 5.18), tiny[*VA 页 2*\ `0x4000_2000`], bg: okcol.lighten(90%), c: okcol)

  // OS 页表映射到非连续物理页帧（文字置于虚线上方不交叉）
  content((3.40, 4.38), anchor: "center", tiny(text(fill: warn)[经页表映射后散落在碎片化 DRAM 离散页帧]))
  line((1.32, 4.20), (5.82, 3.84), stroke: (paint: ink, thickness: 0.65pt, dash: "dashed"), mark: arrow(ink))
  line((3.40, 4.20), (1.02, 3.84), stroke: (paint: ink, thickness: 0.65pt, dash: "dashed"), mark: arrow(ink))
  line((5.48, 4.20), (3.50, 3.84), stroke: (paint: ink, thickness: 0.65pt, dash: "dashed"), mark: arrow(ink))

  unit(draw, (0.28, 3.06), (1.76, 3.80), tiny[*PA `0x2000`*\ 映射 VA1], new: true)
  unit(draw, (1.86, 3.06), (2.66, 3.80), tiny[他用\ 页帧], bg: grey, c: ink.lighten(30%))
  unit(draw, (2.76, 3.06), (4.24, 3.80), tiny[*PA `0x7000`*\ 映射 VA2], new: true)
  unit(draw, (4.34, 3.06), (5.04, 3.80), tiny[内核\ 占用], bg: grey, c: ink.lighten(30%))
  unit(draw, (5.14, 3.06), (6.54, 3.80), tiny[*PA `0x9000`*\ 映射 VA0], new: true)

  // 分散聚集描述符表 (SGL)
  rect((0.28, 1.28), (6.52, 2.84), radius: 0.10, fill: white, stroke: 0.8pt + accent)
  content((3.40, 2.60), anchor: "center", tiny(text(fill: accent)[*主存中的分散聚集描述符表（Scatter-Gather List）*]))
  unit(draw, (0.46, 1.44), (2.34, 2.38), tiny[*描述符 0*\ `PA = 0x9000`\ `Len = 4096`], bg: accent.lighten(92%), c: accent)
  unit(draw, (2.46, 1.44), (4.34, 2.38), tiny[*描述符 1*\ `PA = 0x2000`\ `Len = 4096`], bg: accent.lighten(92%), c: accent)
  unit(draw, (4.46, 1.44), (6.34, 2.38), tiny[*描述符 2*\ `PA = 0x7000`\ `Len=4K, 尾`], bg: accent.lighten(92%), c: accent)

  line((3.40, 1.28), (3.40, 0.96), stroke: 0.85pt + accent, mark: arrow(accent))
  unit(draw, (0.28, 0.16), (6.52, 0.94),
    tiny[*SG-DMA 硬件自动遍历三段拼成 12 KiB 数据帧*\ 单次门铃与单次中断，免除内核连续缓冲拷贝],
    bg: okcol.lighten(90%), c: okcol)

  // 右栏：SQ / CQ 双环形缓冲与相位翻转位 (7.10 .. 14.20)
  rect((7.10, 0), (14.20, 6.05), radius: 0.12, fill: grey.lighten(60%), stroke: 0.7pt + ink.lighten(40%))
  content((10.65, 5.76), anchor: "center", small[*无锁提交队列（SQ）与完成队列（CQ）双环*])

  // SQ 区域
  rect((7.30, 3.66), (14.00, 5.44), radius: 0.10, fill: white, stroke: 0.8pt + accent)
  content((10.65, 5.22), anchor: "center", tiny(text(fill: accent)[*提交队列 SQ（主存环形缓冲，CPU 写尾、设备读头）*]))
  unit(draw, (7.48, 3.80), (8.98, 4.72), tiny[*槽 0*\ 已完成], bg: grey, c: ink.lighten(30%))
  unit(draw, (9.08, 3.80), (10.58, 4.72), tiny[*槽 1*\ `Req 101`\ SGL 指针], new: true)
  unit(draw, (10.68, 3.80), (12.18, 4.72), tiny[*槽 2*\ `Req 102`\ SGL 指针], new: true)
  unit(draw, (12.28, 3.80), (13.82, 4.72), tiny[*槽 3*\ 空闲待写], bg: white, c: ink.lighten(30%))

  content((9.83, 4.92), anchor: "center", tiny(text(fill: accent)[`sq_head=1`]))
  content((13.05, 4.92), anchor: "center", tiny(text(fill: okcol)[`sq_tail=3`]))

  // 中间：DMA 引擎与批量门铃
  unit(draw, (7.30, 2.42), (10.42, 3.32),
    tiny[*CPU 攒批写一次门铃*\ `Doorbell = sq_tail`], bg: okcol.lighten(90%), c: okcol)
  unit(draw, (10.88, 2.42), (14.00, 3.32),
    tiny[*高速外设 DMA 引擎*\ 取指执行并写回完成项], new: true)
  line((10.44, 2.87), (10.86, 2.87), stroke: 0.85pt + accent, mark: arrow(accent))
  line((9.83, 3.78), (12.00, 3.34), stroke: 0.8pt + accent, mark: arrow(accent))

  // CQ 区域
  rect((7.30, 0.16), (14.00, 2.14), radius: 0.10, fill: white, stroke: 0.8pt + okcol)
  content((10.65, 1.92), anchor: "center", tiny(text(fill: okcol)[*完成队列 CQ（设备写尾翻转 Phase，CPU 读主存头）*]))
  unit(draw, (7.48, 0.78), (8.98, 1.70), tiny[*槽 0*\ `Req 104`\ `phase = 0`], bg: okcol.lighten(88%), c: okcol)
  unit(draw, (9.08, 0.78), (10.58, 1.70), tiny[*槽 1*\ 旧项残留\ `phase = 1`], bg: grey, c: ink.lighten(30%))
  unit(draw, (10.68, 0.78), (12.18, 1.70), tiny[*槽 2*\ 旧项残留\ `phase = 1`], bg: grey, c: ink.lighten(30%))
  unit(draw, (12.28, 0.78), (13.82, 1.70), tiny[*槽 3*\ 旧项残留\ `phase = 1`], bg: grey, c: ink.lighten(30%))

  line((12.44, 2.40), (8.23, 1.72), stroke: 0.8pt + okcol, mark: arrow(okcol))
  content((10.65, 0.44), anchor: "center",
    tiny[回绕越过槽 `0` 时期望相位由 `1` 翻 `0`，免清零旧项且零 MMIO 读])
})
