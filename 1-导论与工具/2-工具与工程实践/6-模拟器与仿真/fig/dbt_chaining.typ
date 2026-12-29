#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.35, 4.75), (5.25, 6.50),
    [1. 扫描目标基本块\ #small(text(fill: muted)[单入口取指至分支])],
    bg: panel, c: ink)

  card(draw, (6.20, 4.75), (11.30, 6.50),
    [2. 平台无关微操作 IR\ #small(text(fill: muted)[常量折叠与寄存器分配])],
    bg: accent.lighten(91%), c: accent)

  card(draw, (12.25, 4.75), (17.15, 6.50),
    [3. 生成宿主机器码\ #small(text(fill: muted)[摊销循环重译码开销])],
    bg: accent.lighten(91%), c: accent)

  line((5.25, 5.62), (6.20, 5.62), stroke: 0.9pt + accent, mark: arrow(accent))
  line((11.30, 5.62), (12.25, 5.62), stroke: 0.9pt + accent, mark: arrow(accent))
  line((9.50, 4.75), (9.50, 3.95), stroke: 0.9pt + accent, mark: arrow(accent))

  rect((0.35, 0.45), (11.75, 3.95), radius: 0.14, fill: accent.lighten(95%), stroke: 0.9pt + accent)
  content((6.05, 3.55), anchor: "center", small(text(fill: accent)[翻译代码缓存（原生指令连续执行）]))

  card(draw, (0.85, 1.45), (5.05, 3.05),
    [缓存块 TB1\ #small(text(fill: muted)[脱离解释主循环])],
    bg: white, c: accent)

  card(draw, (6.95, 1.45), (11.20, 3.05),
    [缓存块 TB2\ #small(text(fill: muted)[块首轮询虚拟中断])],
    bg: white, c: accent)

  line((5.05, 2.38), (6.95, 2.38), stroke: 1.0pt + ok_c, mark: arrow(ok_c))
  content((6.00, 2.74), anchor: "center", small(text(fill: ok_c)[块链接直跳]))

  line((9.08, 1.45), (9.08, 0.85), (2.95, 0.85), (2.95, 1.45), stroke: 0.9pt + ok_c, mark: arrow(ok_c))
  content((6.00, 0.62), anchor: "center", small(text(fill: ok_c)[循环回边原地修补]))

  card(draw, (12.45, 0.45), (17.15, 3.95),
    [代码页写保护钩子\ #v(3pt) #small(text(fill: muted)[侦测自修改写入\ 按页清空陈旧块\ 解除入边块链接])],
    bg: bad.lighten(94%), c: bad)

  line((12.45, 2.20), (11.75, 2.20), stroke: 0.9pt + bad, mark: arrow(bad))
})
