// 基址与界限：每个程序有自己的基址和界限，硬件检查并加上基址。
#import "common.typ": *
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)
#canvas(length: 0.75cm, {
  import draw: *
  unit(false, (0, 3.0), (2.6, 4.6), [CPU\ #small[程序 A]])
  wire(false, (2.6, 3.8), (5.0, 3.8))
  content((3.8, 3.85), anchor: "south", small[虚拟地址 va])
  // 界限检查
  unit(true, (5.0, 3.0), (7.6, 4.6), [va < bound？])
  unit(true, (5.0, 6.0), (7.6, 7.4), [bound], state: true)
  wire(true, (6.3, 6.0), (6.3, 4.6))
  // 越界
  wire(true, (6.3, 3.0), (6.3, 1.4))
  unit(true, (4.6, 0.2), (8.0, 1.4), [访问异常\ #small[mcause 为 1、5 或 7]])
  // 加基址
  wire(true, (7.6, 3.8), (9.6, 3.8))
  content((8.6, 3.85), anchor: "south", small[是])
  unit(true, (9.6, 3.0), (11.6, 4.6), [+])
  unit(true, (9.6, 6.0), (11.6, 7.4), [base], state: true)
  wire(true, (10.6, 6.0), (10.6, 4.6))
  wire(true, (11.6, 3.8), (14.2, 3.8))
  content((12.9, 3.85), anchor: "south", small[物理地址 pa])
  // 物理内存
  rect((14.2, -0.6), (17.2, 7.8), stroke: 0.8pt + ink)
  content((15.7, 8.3), [*物理内存*])
  rect((14.2, 2.2), (17.2, 5.4), stroke: 1.6pt + accent, fill: accent.lighten(80%))
  content((15.7, 3.8), align(center)[程序 A 的区域\ #small[大小为 bound]])
  line((14.2, 2.2), (17.2, 2.2), stroke: 0.8pt + ink)
  content((17.35, 5.4), anchor: "west", small[base + bound])
  content((17.35, 2.2), anchor: "west", small[base])
  rect((14.2, 0.2), (17.2, 1.4), stroke: 0.8pt + ink, fill: statefill)
  content((15.7, 0.8), small[程序 B 的区域])
})
