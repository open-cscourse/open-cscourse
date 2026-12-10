// 单级页表：用虚拟页号作下标查表，得到物理页号，页内偏移原样保留。
#import "common.typ": *
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 7.5pt, fill: ink)
#canvas(length: 0.75cm, {
  import draw: *
  // 虚拟地址
  content((-0.2, 7.2), anchor: "east", [虚拟地址])
  rect((0, 6.7), (6.0, 7.7), stroke: 0.8pt + ink)
  rect((6.0, 6.7), (9.0, 7.7), stroke: 0.8pt + ink, fill: statefill)
  line((6.0, 6.7), (6.0, 7.7), stroke: 0.8pt + ink)
  content((3.0, 7.2), [虚拟页号 VPN（20 位）])
  content((7.5, 7.2), [页内偏移（12 位）])
  // 页表
  unit(true, (0.0, 0.2), (6.0, 5.0), [])
  for i in range(1, 5) { line((0.0, 0.2 + i * 0.96), (6.0, 0.2 + i * 0.96), stroke: 0.5pt + accent) }
  let row(k, vpn, body, hl: false) = {
    let y0 = 4.04 - k * 0.96
    if hl { rect((0.0, y0), (6.0, y0 + 0.96), fill: accent.lighten(55%), stroke: 0.5pt + accent) }
    content((1.6, y0 + 0.48), small(vpn)); content((4.4, y0 + 0.48), small(body))
  }
  row(0, [VPN = 0], [V = 1，PPN = 0x50])
  row(1, [VPN = 1], [V = 1，PPN = 0x60], hl: true)
  row(2, [VPN = 2], [V = 0])
  row(3, [VPN = 3], [V = 1，PPN = 0x7f])
  row(4, [VPN = 2#super[20] − 1], [V = 0])
  content((3.0, -0.4), small[*页表*：2#super[20] 个表项，每项 4 字节，共 4 MiB])
  content((-0.2, 4.5), anchor: "east", small[页表基址 ptbr])
  wire(true, (-0.2, 4.5), (0.0, 4.5))
  // VPN 作下标
  wire(true, (3.0, 6.7), (3.0, 3.0))
  content((3.1, 5.8), anchor: "west", small[作下标])
  // 物理地址
  wire(true, (6.0, 3.5), (8.5, 3.5), (8.5, 4.4))
  content((6.8, 4.9), anchor: "east", [物理地址])
  rect((7.0, 4.4), (10.0, 5.4), stroke: 0.8pt + ink, fill: accent.lighten(80%))
  rect((10.0, 4.4), (13.0, 5.4), stroke: 0.8pt + ink, fill: statefill)
  content((8.5, 4.9), small[物理页号 PPN])
  content((11.5, 4.9), small[页内偏移])
  wire(false, (7.5, 6.7), (7.5, 6.2), (11.5, 6.2), (11.5, 5.4))
  content((9.5, 6.4), anchor: "south", small[偏移不变])
})
