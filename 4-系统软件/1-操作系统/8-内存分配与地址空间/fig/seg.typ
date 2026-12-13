// 第 1 步：分段的地址翻译。逻辑地址的高四位选段，硬件查段表取出基址与界限，
// 先比界限、再比权限，都过了才加上基址得到物理地址。数字取自 ../code/m1.c 的 t 模式。
#import "common.typ": *
#show: base
#let segs = (("0 代码", "0x10000", "0x2400", "读、执行"), ("1 只读数据", "0x12400", "0x0800", "读"),
  ("2 可写数据", "0x12c00", "0x1000", "读、写"), ("3 栈", "0x20000", "0x4000", "读、写"))
#canvas(length: 1cm, {
  import draw: *
  // 逻辑地址
  unit(draw, (0, 4.3), (1.5, 4.9), tiny[段号 0x2], new: true)
  unit(draw, (1.5, 4.3), (4.6, 4.9), tiny[段内偏移 0x0000008], new: true)
  content((2.3, 5.0), anchor: "south", small[进程甲写一个全局变量，逻辑地址 0x20000008])
  // 段表
  content((1.6, 3.9), anchor: "north-west", small[进程甲的段表])
  for (i, (name, base, limit, perm)) in segs.enumerate() {
    let y = 3.1 - i * 0.52
    unit(draw, (0, y), (1.5, y + 0.46), tiny[#name], new: i == 2)
    unit(draw, (1.5, y), (2.7, y + 0.46), tiny[#base], new: i == 2)
    unit(draw, (2.7, y), (3.9, y + 0.46), tiny[#limit], new: i == 2)
    unit(draw, (3.9, y), (5.6, y + 0.46), tiny[#perm], new: i == 2)
  }
  content((0.75, 3.62), tiny[段], anchor: "south")
  content((2.1, 3.62), tiny[基址], anchor: "south")
  content((3.3, 3.62), tiny[界限], anchor: "south")
  content((4.75, 3.62), tiny[权限], anchor: "south")
  line((0.75, 4.3), (0.75, 2.6), stroke: 0.8pt + accent, mark: arrow(accent))
  // 两道检查
  unit(draw, (6.2, 2.1), (8.5, 2.7), tiny[偏移 < 界限？], col: warn, bg: warn.lighten(92%))
  unit(draw, (6.2, 1.3), (8.5, 1.9), tiny[权限够？], col: warn, bg: warn.lighten(92%))
  line((5.6, 2.4), (6.2, 2.4), stroke: 0.7pt + ink, mark: arrow(ink))
  line((5.6, 1.6), (6.2, 1.6), stroke: 0.7pt + ink, mark: arrow(ink))
  content((8.6, 2.4), anchor: "west", tiny(text(fill: warn)[过不去就报段内偏移越界]))
  content((8.6, 1.6), anchor: "west", tiny(text(fill: warn)[过不去就报权限不足]))
  // 加法与物理内存
  circle((7.35, 0.5), radius: 0.26, stroke: 0.8pt + accent)
  content((7.35, 0.5), tiny[+])
  line((7.35, 1.3), (7.35, 0.76), stroke: 0.7pt + ink, mark: arrow(ink))
  content((7.9, 0.5), anchor: "west", tiny[物理地址 0x12c08])
  // 物理内存里两个进程各自的段
  let bar(x, y, w, h, body, new) = { unit(draw, (x, y), (x + w, y + h), tiny[#body], new: new) }
  content((0, -0.3), anchor: "north-west", small[物理内存])
  bar(0.0, -1.6, 1.4, 0.55, [共用的代码], true)
  bar(1.4, -1.6, 0.8, 0.55, [甲只读], false)
  bar(2.2, -1.6, 1.0, 0.55, [甲可写], true)
  bar(3.2, -1.6, 1.3, 0.55, [甲的栈], false)
  bar(4.5, -1.6, 0.6, 0.55, [空洞], false)
  bar(5.1, -1.6, 0.8, 0.55, [乙只读], false)
  bar(5.9, -1.6, 1.0, 0.55, [乙可写], true)
  bar(6.9, -1.6, 1.3, 0.55, [乙的栈], false)
  bar(8.2, -1.6, 0.9, 0.55, [空洞], false)
  bar(9.1, -1.6, 1.4, 0.55, [别的进程], false)
  line((7.35, 0.24), (2.7, -0.99), stroke: (paint: accent, thickness: 0.7pt), mark: arrow(accent))
  content((0, -1.75), anchor: "north-west", small[进程乙的三个私有段整体挪了 0x40000，代码段两进程共用。])
})
