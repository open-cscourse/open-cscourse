#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 3.15), (8.0, 5.55), radius: 0.14, fill: panel, stroke: 0.75pt + ink.lighten(40%))
  content((4.0, 5.20), anchor: "center", [*独立端口编址 PMIO（传统 x86）*])

  box-node(draw, (0.35, 3.42), (3.65, 4.85),
    [*专用 I/O 指令*\ #small[`IN` 与 `OUT` 访问]],
    bg: white, c: ink)

  line((3.65, 4.14), (4.35, 4.14), stroke: 0.85pt + ink, mark: arrow(ink))

  box-node(draw, (4.35, 3.42), (7.65, 4.85),
    [*64 KiB 端口空间*\ #small[与主存地址完全隔离]],
    bg: white, c: ink)

  rect((8.4, 3.15), (16.8, 5.55), radius: 0.14, fill: panel, stroke: 0.85pt + accent)
  content((12.6, 5.20), anchor: "center", text(fill: accent)[*内存映射编址 MMIO（RISC-V / ARM / PCIe）*])

  box-node(draw, (8.75, 3.42), (12.15, 4.85),
    [*常规访存指令*\ #small[复用 `lw` 与 `sw`]],
    bg: accent.lighten(90%), c: accent)

  line((12.15, 4.14), (12.85, 4.14), stroke: 0.85pt + accent, mark: arrow(accent))

  box-node(draw, (12.85, 3.42), (16.45, 4.85),
    [*统一物理地址译码*\ #small[主存与外设窗口共享]],
    bg: accent.lighten(90%), c: accent)

  rect((0.0, 0.20), (16.8, 2.90), radius: 0.14, fill: panel, stroke: 0.75pt + ink.lighten(40%))
  content((8.4, 2.56), anchor: "center", [*MMIO 寄存器访问三重强序通路*])

  box-node(draw, (0.35, 0.45), (5.30, 2.20),
    [*编译器 `volatile`*\ #small[禁止寄存器缓存\ 逐次生成访存指令]],
    bg: accent.lighten(90%), c: accent)

  line((5.30, 1.32), (5.95, 1.32), stroke: 0.9pt + accent, mark: arrow(accent))

  box-node(draw, (5.95, 0.45), (10.85, 2.20),
    [*硬件栅栏 `fence`*\ #small[排空核内写缓冲\ 数据先于门铃可见]],
    bg: okcol.lighten(90%), c: okcol)

  line((10.85, 1.32), (11.50, 1.32), stroke: 0.9pt + okcol, mark: arrow(okcol))

  box-node(draw, (11.50, 0.45), (16.45, 2.20),
    [*不可缓存页属性*\ #small[旁路 SRAM 缓存\ 禁止预取与写合并]],
    bg: bad.lighten(92%), c: bad)
})
