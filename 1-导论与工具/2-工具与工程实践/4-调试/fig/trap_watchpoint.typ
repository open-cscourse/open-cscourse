#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // Left: Software breakpoint 4-step loop
  content((0.0, 6.20), anchor: "west", [*软件断点四步闭环（代码段不限数量）*])

  box_node(draw, (0.0, 3.55), (5.0, 5.65),
    [*1. 存原码写 `0xCC`* \ #small[覆写目标指令首字节]],
    bg: accent.lighten(90%), c: accent)

  line((5.05, 4.60), (6.35, 4.60), stroke: 0.85pt + accent, mark: arrow(accent))
  content((5.70, 4.90), anchor: "south", small(text(fill: accent)[放行]))

  box_node(draw, (6.4, 3.55), (11.4, 5.65),
    [*2. 命中陷入内核* \ #small[PC 进一并发信号]],
    bg: bad.lighten(90%), c: bad)

  line((8.90, 3.50), (8.90, 2.55), stroke: 0.85pt + bad, mark: arrow(bad))
  content((9.15, 3.02), anchor: "west", small(text(fill: bad)[挂起]))

  box_node(draw, (6.4, 0.40), (11.4, 2.50),
    [*3. 回退 PC 写原码* \ #small[还原现场供交互检视]],
    bg: white, c: ink)

  line((6.35, 1.45), (5.05, 1.45), stroke: 0.85pt + ink, mark: arrow(ink))
  content((5.70, 1.75), anchor: "south", small[继续])

  box_node(draw, (0.0, 0.40), (5.0, 2.50),
    [*4. 单步执行并重装* \ #small[跨过原指令再写 `0xCC`]],
    bg: ok_col.lighten(90%), c: ok_col)

  line((2.50, 2.55), (2.50, 3.50), stroke: 0.85pt + ok_col, mark: arrow(ok_col))
  content((2.75, 3.02), anchor: "west", small(text(fill: ok_col)[循环]))

  // Divider
  line((12.0, 0.30), (12.0, 6.35), stroke: (paint: ink.lighten(55%), thickness: 0.75pt, dash: "dashed"))

  // Right: Hardware data watchpoint
  content((12.5, 6.20), anchor: "west", text(fill: accent)[*硬件数据观察点*])

  box_node(draw, (12.5, 3.55), (17.6, 5.65),
    [*调试寄存器 `DR0..DR3`* \ #small[装填被监控数据地址]],
    bg: accent.lighten(90%), c: accent)

  line((15.05, 3.50), (15.05, 2.55), stroke: 0.85pt + accent, mark: arrow(accent))
  content((15.30, 3.02), anchor: "west", small(text(fill: accent)[比对]))

  box_node(draw, (12.5, 0.40), (17.6, 2.50),
    [*流水线访存写命中* \ #small[零插桩当场触发停机]],
    bg: bad.lighten(88%), c: bad)
})
