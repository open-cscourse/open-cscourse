#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0.35, 3.85), (17.15, 6.45), radius: 0.14, fill: panel, stroke: 0.85pt + ink)
  content((8.75, 6.05), anchor: "center", [百亿指令流切分提取基本块向量（BBV）聚类选点])

  card(draw, (0.75, 4.25), (3.65, 5.50), small[区间 1\ 初始化期], bg: white, c: muted)
  card(draw, (3.90, 4.25), (7.05, 5.50), small[区间 2（代表点）\ 密集计算簇], bg: accent.lighten(88%), c: accent)
  card(draw, (7.30, 4.25), (10.15, 5.50), small[区间 3\ 同簇重复], bg: accent.lighten(95%), c: ink)
  card(draw, (10.40, 4.25), (13.55, 5.50), small[区间 4（代表点）\ 流式访存簇], bg: bad.lighten(91%), c: bad)

  card(draw, (14.25, 4.25), (16.85, 5.50), small[代表点\ 与簇权重], bg: white, c: accent)
  line((13.55, 4.88), (14.25, 4.88), stroke: 0.85pt + accent, mark: arrow(accent))

  line((5.48, 4.25), (3.10, 2.85), stroke: 0.85pt + accent, mark: arrow(accent))
  line((11.98, 4.25), (3.10, 2.85), stroke: 0.85pt + bad, mark: arrow(bad))

  card(draw, (0.35, 0.55), (5.55, 2.85),
    [1. 恢复架构检查点\ #small(text(fill: muted)[装载 pc、寄存器与内存\ 免除前序长距空跑])],
    bg: panel, c: ink)

  card(draw, (6.20, 0.55), (11.40, 2.85),
    [2. 微结构预热窗口\ #small(text(fill: muted)[填热冷态缓存与分支表\ 消除冷启动缺失失真])],
    bg: bad.lighten(93%), c: bad)

  card(draw, (12.05, 0.55), (17.15, 2.85),
    [3. 窗口精测加权合成\ #small(text(fill: muted)[实测各代表点采样 CPI\ 按簇权重还原总耗时])],
    bg: ok_c.lighten(92%), c: ok_c)

  line((5.55, 1.70), (6.20, 1.70), stroke: 0.9pt + bad, mark: arrow(bad))
  line((11.40, 1.70), (12.05, 1.70), stroke: 0.9pt + ok_c, mark: arrow(ok_c))
})
