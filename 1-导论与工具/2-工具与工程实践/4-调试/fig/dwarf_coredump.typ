#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left top: ELF with DWARF sections
  box_node(draw, (0.0, 3.45), (5.4, 5.95),
    [*ELF 调试符号节区* \ #small[`.debug_line` 行号映射] \ #small[`.debug_frame` 栈展开表]],
    bg: accent.lighten(90%), c: accent)

  // Left bottom: Core dump image
  box_node(draw, (0.0, 0.35), (5.4, 2.85),
    [*Core 核心转储快照* \ #small[崩溃瞬间虚拟内存页] \ #small[寄存器现场 `RIP` 与 `RSP`]],
    bg: bad.lighten(90%), c: bad)

  // Arrows to GDB
  line((5.45, 4.70), (6.75, 3.85), stroke: 0.85pt + accent, mark: arrow(accent))
  content((6.10, 4.55), anchor: "south", small(text(fill: accent)[符号解析]))

  line((5.45, 1.60), (6.75, 2.45), stroke: 0.85pt + bad, mark: arrow(bad))
  content((6.10, 1.72), anchor: "north", small(text(fill: bad)[现场载入]))

  // Center: GDB post-mortem engine
  box_node(draw, (6.8, 1.65), (11.5, 4.65),
    [*GDB 事后剖析引擎* \ #small[指令地址还原源码行号] \ #small[沿帧表逆向展开调用链]],
    bg: white, c: ink, w: 0.95pt)

  line((11.55, 3.15), (12.75, 3.15), stroke: 0.9pt + accent, mark: arrow(accent))
  content((12.15, 3.42), anchor: "south", small(text(fill: accent)[还原栈帧]))

  // Right: reconstructed call stack frames
  box_node(draw, (12.8, 4.30), (17.6, 5.95),
    [*栈帧 0 `alloc:84`* \ #small[解引用脏指针崩溃处]],
    bg: bad.lighten(88%), c: bad)

  box_node(draw, (12.8, 2.32), (17.6, 3.97),
    [*栈帧 1 `parse:142`* \ #small[检视局部变量与实参]],
    bg: accent.lighten(92%), c: accent)

  box_node(draw, (12.8, 0.35), (17.6, 2.00),
    [*栈帧 2 `worker:39`* \ #small[定位上游请求入口]],
    bg: soft, c: ink)
})
