// 从单机通用计算走向大规模智能计算软硬件协同的系统全景脉络。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上排：七十余年算力与体系结构三阶段演进
  box_node(draw, (0.3, 4.4), (5.5, 6.9),
    [*1971–2004 单核提频*\ #small[摩尔与登纳德缩放\ 主频攀升至数 GHz]],
    fill_c: white, stroke_c: ink)

  box_node(draw, (6.1, 4.4), (11.3, 6.9),
    [*2005–2012 多核并发*\ #small[功耗墙制约主频\ 同构多核与深层缓存]],
    fill_c: soft, stroke_c: ink)

  box_node(draw, (11.9, 4.4), (17.3, 6.9),
    [*2012 至今 智算协同*\ #small[算力增速超越微缩\ 专用加速器与万卡网]],
    fill_c: accent.lighten(88%), stroke_c: accent, w: 1.0pt)

  line((5.5, 5.65), (6.1, 5.65), stroke: 1.0pt + ink, mark: arr(ink))
  line((11.3, 5.65), (11.9, 5.65), stroke: 1.0pt + accent, mark: arr(accent))

  // 向下映射到全书三篇九章知识版图
  line((2.9, 4.4), (2.9, 3.4), stroke: 0.85pt + line_grey, mark: arr(line_grey))
  line((8.7, 4.4), (8.7, 3.4), stroke: 0.85pt + line_grey, mark: arr(line_grey))
  line((14.6, 4.4), (14.6, 3.4), stroke: 0.85pt + accent, mark: arr(accent))

  box_node(draw, (0.3, 0.5), (5.5, 3.4),
    [*第一篇 系统基础（1–4 章）*\ #small[数据表示、处理器存储\ 操作系统与分布式]],
    fill_c: soft, stroke_c: ink)

  box_node(draw, (6.1, 0.5), (11.3, 3.4),
    [*第二篇 并行智算（5–8 章）*\ #small[并发模型、大模型算法\ AI 编译与万卡训练推理]],
    fill_c: accent.lighten(92%), stroke_c: accent)

  box_node(draw, (11.9, 0.5), (17.3, 3.4),
    [*第三篇 横贯专题（9 章）*\ #small[系统安全、现代密码学\ 硬件可靠性与前沿计算]],
    fill_c: white, stroke_c: ink)
})
