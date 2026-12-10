// Sv32 两级页表的遍历：satp 给出根页表，VPN[1] 和 VPN[0] 依次作下标，叶子页表项给出物理页号。
#import "common.typ": *
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)
#canvas(length: 0.75cm, {
  import draw: *
  // 虚拟地址
  content((-0.2, 9.5), anchor: "east", [虚拟地址])
  rect((0, 9.0), (4.0, 10.0), stroke: 0.8pt + ink, fill: accent.lighten(80%))
  rect((4.0, 9.0), (8.0, 10.0), stroke: 0.8pt + ink, fill: accent.lighten(80%))
  rect((8.0, 9.0), (12.0, 10.0), stroke: 0.8pt + ink, fill: luma(238))
  content((2.0, 9.5), [VPN\[1\]]); content((6.0, 9.5), [VPN\[0\]]); content((10.0, 9.5), [页内偏移])
  // satp
  unit(false, (-3.8, 7.0), (-0.9, 8.2), [satp\ #small[根页表的 PPN]], state: true)
  wire(true, (-0.9, 7.6), (0.3, 7.6))
  // 根页表：四行，第三行是被选中的指针项
  let table(x0, y0, x1, sel, body, title) = {
    rect((x0, y0), (x1, y0 + 4.2), stroke: 1.6pt + accent, fill: accent.lighten(92%), radius: 0.12)
    for i in range(1, 4) { line((x0, y0 + i * 1.05), (x1, y0 + i * 1.05), stroke: 0.5pt + accent) }
    rect((x0, y0 + sel * 1.05), (x1, y0 + (sel + 1) * 1.05), stroke: 0.5pt + accent, fill: accent.lighten(55%))
    content(((x0 + x1) / 2, y0 + (sel + 0.5) * 1.05), align(center, tiny(body)))
    content(((x0 + x1) / 2, y0 - 0.45), small(title))
  }
  table(0.3, 4.4, 3.7, 1, [指针项\ R、W、X 全为 0], [根页表，1024 项])
  wire(true, (2.0, 9.0), (2.0, 6.5))
  content((2.1, 8.6), anchor: "west", tiny[作下标])
  // 第 0 级页表
  table(4.6, 0.6, 8.0, 1, [叶子项\ R、W、X 不全为 0], [第 0 级页表，1024 项])
  wire(true, (3.7, 5.45), (4.15, 5.45), (4.15, 4.4), (4.6, 4.4))
  content((3.95, 5.0), anchor: "east", tiny[PPN])
  wire(true, (5.4, 9.0), (5.4, 2.7))
  content((5.5, 8.6), anchor: "west", tiny[作下标])
  // 物理页帧
  rect((9.2, 0.6), (12.4, 4.8), stroke: 0.8pt + ink, radius: 0.12)
  rect((9.2, 1.7), (12.4, 2.4), stroke: 0.5pt + ink, fill: luma(225))
  content((10.8, 3.8), align(center)[物理页帧\ #small[4 KiB]])
  content((12.55, 2.05), anchor: "west", small[目标字节])
  wire(true, (8.0, 1.65), (9.2, 1.65))
  content((8.6, 1.85), anchor: "south", tiny[PPN])
  wire(false, (10.0, 9.0), (10.0, 2.05))
  content((10.1, 8.6), anchor: "west", tiny[作偏移])
})
