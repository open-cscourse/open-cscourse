// 4 MiB 超级页：遍历在第一级页表就遇到叶子，虚拟地址的低 22 位整体作为页内偏移。
#import "common.typ": *
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)
#canvas(length: 0.75cm, {
  import draw: *
  content((-0.2, 9.5), anchor: "east", [虚拟地址])
  rect((0, 9.0), (4.0, 10.0), stroke: 0.8pt + ink, fill: luma(238))
  rect((4.0, 9.0), (12.0, 10.0), stroke: 1.6pt + accent, fill: accent.lighten(80%))
  line((4.0, 9.0), (4.0, 10.0), stroke: 0.6pt + ink, )
  content((2.0, 9.5), [VPN\[1\]]); content((8.0, 9.5), [22 位页内偏移（原 VPN\[0\] 与页内偏移）])
  // 根页表
  rect((0.3, 3.6), (3.7, 7.8), stroke: 0.8pt + ink, radius: 0.12)
  for i in range(1, 4) { line((0.3, 3.6 + i * 1.05), (3.7, 3.6 + i * 1.05), stroke: 0.5pt + ink) }
  rect((0.3, 4.65), (3.7, 5.7), stroke: 1.6pt + accent, fill: accent.lighten(55%))
  content((2.0, 5.175), align(center, tiny[叶子项\ R、W、X 不全为 0]))
  content((2.0, 3.15), small[根页表，1024 项])
  wire(false, (2.0, 9.0), (2.0, 5.7))
  content((2.1, 8.6), anchor: "west", tiny[作下标])
  // 4 MiB 页帧
  rect((7.0, 0.6), (11.6, 7.8), stroke: 0.8pt + ink, radius: 0.12)
  content((9.3, 6.6), align(center)[物理上连续的 4 MiB\ #small[起始地址是 4 MiB 的整数倍\ （PPN\[0\] 必须为 0）]])
  rect((7.0, 2.2), (11.6, 2.9), stroke: 0.5pt + ink, fill: luma(225))
  content((11.75, 2.55), anchor: "west", small[目标字节])
  wire(true, (3.7, 5.175), (7.0, 5.175))
  content((5.35, 5.35), anchor: "south", tiny[PPN])
  wire(true, (9.3, 9.0), (9.3, 2.9))
  content((9.4, 8.6), anchor: "west", tiny[作偏移])
  content((1.0, 1.4), small[遍历到这里就结束了，\ 不再读第 0 级页表。], anchor: "west")
})
