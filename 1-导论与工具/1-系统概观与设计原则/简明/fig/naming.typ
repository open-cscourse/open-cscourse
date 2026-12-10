// 名字经过一个上下文解析成对象；每处解析旁边配一个缓存。
#import "@preview/cetz:0.5.3": canvas, draw
#let accent = rgb("#0B7285")
#let ink = rgb("#1F2D3A")
#set page(width: auto, height: auto, margin: 6pt, fill: white)
#set text(font: ("Fira Sans", "Noto Sans CJK SC"), size: 9pt, fill: ink)
#let light = accent.lighten(88%)
#let mk(c) = (end: ">", fill: c, scale: 0.65)
#let bx(a, b, label, fl: white, sc: ink, sz: 9pt) = {
  import draw: *
  rect(a, b, fill: fl, stroke: 1.2pt + sc, radius: 0.1)
  content(((a.at(0) + b.at(0)) / 2, (a.at(1) + b.at(1)) / 2), text(size: sz, fill: sc, label))
}
#let rows = (
  ([文件路径 /home/a.txt], [目录], [磁盘上的数据块], [目录项缓存]),
  ([域名], [域名系统], [IP 地址], [本地 DNS 缓存]),
  ([函数名 printf], [符号表], [指令地址], [GOT 里填好的地址]),
  ([虚拟地址], [页表], [物理地址], [TLB]),
)
#canvas(length: 0.8cm, {
  import draw: *
  content((1.9, 1.0), text(weight: "bold")[名字])
  content((7.0, 1.0), text(weight: "bold", fill: accent)[在上下文中解析])
  content((12.1, 1.0), text(weight: "bold")[对象])
  content((15.2, 1.0), anchor: "west", text(weight: "bold", fill: accent)[旁边的缓存])
  for (i, (n, ctx, obj, cache)) in rows.enumerate() {
    let y = -i * 1.35
    bx((0, y - 0.45), (3.8, y + 0.45), n, sz: 8pt)
    bx((5.4, y - 0.45), (8.6, y + 0.45), ctx, sc: accent, fl: light, sz: 8pt)
    bx((10.2, y - 0.45), (14.0, y + 0.45), obj, sz: 8pt)
    line((3.8, y), (5.4, y), stroke: 1.2pt + ink, mark: mk(ink))
    line((8.6, y), (10.2, y), stroke: 1.2pt + ink, mark: mk(ink))
    content((15.2, y), anchor: "west", text(size: 7.5pt, fill: accent, cache))
    line((14.2, y), (15.1, y), stroke: (paint: accent, thickness: 0.8pt, dash: "dashed"))
  }
})
