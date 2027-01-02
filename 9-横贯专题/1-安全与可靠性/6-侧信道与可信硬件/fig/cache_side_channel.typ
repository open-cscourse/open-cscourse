// 共享组相联缓存时序侧信道：Prime+Probe 对比 Flush+Reload
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上半部：Prime+Probe（无需共享页，缓存组冲突粒度）
  rect((0, 4.1), (18.2, 7.7), radius: 0.14, fill: slate_bg, stroke: 0.75pt + orange)
  content((9.1, 7.22), anchor: "center", text(fill: orange)[Prime+Probe（无需共享内存页，缓存组粒度）])

  boxnode(draw, (0.35, 4.5), (5.75, 6.65),
    small(text(fill: blue)[1. 预填充（Prime）\ 填满目标缓存组 $s$ 全部 $W$ 路]),
    bg: blue_bg, c: blue)
  line((5.75, 5.58), (6.4, 5.58), stroke: 0.85pt + slate, mark: arrow(slate))

  boxnode(draw, (6.4, 4.5), (11.8, 6.65),
    small(text(fill: orange)[2. 等待受害者运行\ 同组秘密访存踢出 1 路槽位]),
    bg: orange_bg, c: orange)
  line((11.8, 5.58), (12.45, 5.58), stroke: 0.85pt + orange, mark: arrow(orange))

  boxnode(draw, (12.45, 4.5), (17.85, 6.65),
    small(text(fill: redc)[3. 探测计时（Probe）\ 重读测得约 84 ns 缺失尖峰]),
    bg: red_bg, c: redc)

  // 下半部：Flush+Reload（依托共享只读页，64 B 单行精度）
  rect((0, 0.0), (18.2, 3.6), radius: 0.14, fill: slate_bg, stroke: 0.75pt + redc)
  content((9.1, 3.12), anchor: "center", text(fill: redc)[Flush+Reload（依托共享只读库页，64 B 单缓存行精度）])

  boxnode(draw, (0.35, 0.4), (5.75, 2.55),
    small(text(fill: blue)[1. 刷出（Flush）\ 执行 `clflush` 逐出共享目标行]),
    bg: blue_bg, c: blue)
  line((5.75, 1.48), (6.4, 1.48), stroke: 0.85pt + slate, mark: arrow(slate))

  boxnode(draw, (6.4, 0.4), (11.8, 2.55),
    small(text(fill: orange)[2. 等待受害者运行\ 触碰分支则重载该行入 LLC]),
    bg: orange_bg, c: orange)
  line((11.8, 1.48), (12.45, 1.48), stroke: 0.85pt + redc, mark: arrow(redc))

  boxnode(draw, (12.45, 0.4), (17.85, 2.55),
    small(text(fill: redc)[3. 重载计时（Reload）\ 约 12 ns 命中即确认触碰该行]),
    bg: red_bg, c: redc)
})
