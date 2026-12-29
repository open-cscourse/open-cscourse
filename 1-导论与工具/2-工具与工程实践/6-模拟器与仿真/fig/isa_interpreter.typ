#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.35, 4.05), (17.35, 5.95), radius: 0.14, fill: panel, stroke: 0.85pt + ink)
  content((8.85, 5.62), anchor: "center", small(text(fill: muted)[目标机架构状态容器]))

  card(draw, (0.80, 4.25), (5.35, 5.28), [程序计数器 pc], bg: white, c: ink)
  card(draw, (5.85, 4.25), (11.35, 5.28), [通用寄存器 x0..x31（x0 恒零）], bg: white, c: ink)
  card(draw, (11.85, 4.25), (16.90, 5.28), [4 KiB 稀疏分页内存字典], bg: white, c: accent)

  card(draw, (0.55, 1.65), (5.35, 3.35),
    [1. 按 pc 取指\ #small(text(fill: muted)[判别 16 或 32 位指令宽])],
    bg: accent.lighten(91%), c: accent)

  card(draw, (6.40, 1.65), (11.30, 3.35),
    [2. 位域掩码译码\ #small(text(fill: muted)[提取操作码与补码扩展])],
    bg: accent.lighten(91%), c: accent)

  card(draw, (12.35, 1.65), (17.15, 3.35),
    [3. 分派执行写回\ #small(text(fill: muted)[跳表间接分支更新状态])],
    bg: accent.lighten(91%), c: accent)

  line((5.35, 2.50), (6.40, 2.50), stroke: 0.9pt + accent, mark: arrow(accent))
  line((11.30, 2.50), (12.35, 2.50), stroke: 0.9pt + accent, mark: arrow(accent))

  line((2.95, 4.05), (2.95, 3.35), stroke: 0.85pt + ink, mark: arrow(ink))
  line((14.75, 3.35), (14.75, 4.05), stroke: 0.85pt + ink, mark: arrow(ink))

  line((14.75, 1.65), (14.75, 0.90), (2.95, 0.90), (2.95, 1.65), stroke: 0.9pt + bad, mark: arrow(bad))
  content((8.85, 0.48), anchor: "center", small(text(fill: bad)[解释循环瓶颈：热点内每条动态指令均重复取指译码并引发宿主间接分支预测失误]))
})
