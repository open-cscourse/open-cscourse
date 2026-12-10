// RISC-V Sv32 的虚拟地址、物理地址、页表项与 satp 寄存器的格式。用法：
//   typst compile --root <仓库根> --input view=va sv32.typ sv32-va.svg
// view 取 va、pte3、pte4、satp。pte3 与 pte4 是同一种页表项，蓝色分别标出
// 两阶段新加的字段：pte3 为物理页号与 V、R、W、X，pte4 为 U、A、D。
#import "common.typ": *
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)
#let view = sys.inputs.at("view", default: "va")
#let U = 0.5                            // 每一位的宽度
// 一行位域。fields 是 (高位, 低位, 名字, 是否为新加) 的列表，nb 是总位数。
#let row(y, nb, fields, title) = {
  import draw: *
  content((-0.3, y + 0.6), anchor: "east", title)
  for (hi, lo, name, new) in fields {
    let x0 = (nb - 1 - hi) * U
    let x1 = (nb - lo) * U
    rect((x0, y), (x1, y + 1.2), stroke: 0.7pt + ink, fill: if new { accent.lighten(78%) } else { luma(238) })
    let w = hi - lo + 1
    if w >= 3 { content(((x0 + x1) / 2, y + 0.6), align(center, text(size: 7pt, name))) }
    else { content(((x0 + x1) / 2, y + 0.6), text(size: 7pt, name)) }
    content((x0 + U / 2, y - 0.3), text(size: 5.5pt, str(hi)))
    if lo != hi { content((x1 - U / 2, y - 0.3), text(size: 5.5pt, str(lo))) }
  }
}
#canvas(length: 0.75cm, {
  import draw: *
  if view == "va" {
    row(2.4, 32, ((31, 22, [VPN\[1\]（10 位）], true), (21, 12, [VPN\[0\]（10 位）], true),
                  (11, 0, [页内偏移（12 位）], true)), [虚拟地址 32 位])
    row(0, 34, ((33, 22, [PPN\[1\]（12 位）], true), (21, 12, [PPN\[0\]（10 位）], true),
                (11, 0, [页内偏移（12 位）], true)), [物理地址 34 位])
    content((8.5, -1.3), small[虚拟地址的页内偏移原样成为物理地址的页内偏移；物理地址比虚拟地址多 2 位。])
  } else if view == "pte3" or view == "pte4" {
    let a = view == "pte3"
    row(0, 32, ((31, 20, [PPN\[1\]（12 位）], a), (19, 10, [PPN\[0\]（10 位）], a), (9, 8, [RSW], false),
                (7, 7, [D], not a), (6, 6, [A], not a), (5, 5, [G], false), (4, 4, [U], not a),
                (3, 3, [X], a), (2, 2, [W], a), (1, 1, [R], a), (0, 0, [V], a)), [页表项 32 位])
    content((8, -1.3), small[V 有效　R 可读　W 可写　X 可执行　U 用户态可访问　G 全局　A 已访问　D 已写过　RSW 留给软件])
  } else {
    row(0, 32, ((31, 31, [M], true), (30, 22, [ASID（9 位）], true), (21, 0, [根页表的物理页号 PPN（22 位）], true)),
        [satp 寄存器])
    content((8, -1.3), small[最高位 MODE（图中记作 M）为 1 表示启用 Sv32，为 0 表示不翻译；ASID 是地址空间标识符。])
  }
})
