// 5.2.1 算术平均、调和平均与几何平均的物理量纲匹配及基准机选择悖论。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 表头提示栏
  content((2.0, 6.75), anchor: "center", small(text(fill: muted)[被汇总物理量]))
  content((7.0, 6.75), anchor: "center", small(text(fill: muted)[唯一自洽均值公式]))
  content((13.8, 6.75), anchor: "center", small(text(fill: muted)[对称实例核算与误用陷阱]))

  // 第 1 行：原始耗时 -> 算术平均
  boxnode(draw, (0.0, 4.65), (4.0, 6.25),
    [原始运行耗时 $T_i$ \ #tiny(text(fill: muted)[量纲：秒（s）])],
    bg: accent.lighten(91%), c: accent)
  line((4.0, 5.45), (4.6, 5.45), stroke: 0.8pt + accent, mark: arrow(accent))
  boxnode(draw, (4.6, 4.65), (9.4, 6.25),
    [算术平均 \ #tiny[$overline(T)_"arith" = 1 / K sum T_i$]],
    bg: white, c: accent)
  line((9.4, 5.45), (10.0, 5.45), stroke: 0.8pt + accent, mark: arrow(accent))
  boxnode(draw, (10.0, 4.65), (17.7, 6.25),
    [#tiny[顺序执行总耗时严格守恒 \ 10 s 与 100 s 平均耗时 55 s，总计 110 s]],
    bg: white, c: accent)

  // 第 2 行：工作速率 -> 调和平均
  boxnode(draw, (0.0, 2.50), (4.0, 4.10),
    [处理速率 $R_i = W_i / T_i$ \ #tiny(text(fill: muted)[量纲：GB/s 或 QPS])],
    bg: okcol.lighten(91%), c: okcol)
  line((4.0, 3.30), (4.6, 3.30), stroke: 0.8pt + okcol, mark: arrow(okcol))
  boxnode(draw, (4.6, 2.50), (9.4, 4.10),
    [加权调和平均 \ #tiny[$overline(R)_"harm" = (sum W_i) / (sum W_i \/ R_i)$]],
    bg: white, c: okcol)
  line((9.4, 3.30), (10.0, 3.30), stroke: 0.8pt + okcol, mark: arrow(okcol))
  boxnode(draw, (10.0, 2.50), (17.7, 4.10),
    [#tiny[各读 1 GB：100 与 10 GB/s 真实速率 18.2 GB/s \ #text(fill: bad)[误取算术平均虚高三倍至 55.0 GB/s]]],
    bg: white, c: okcol)

  // 第 3 行：归一化加速比 -> 几何平均
  boxnode(draw, (0.0, 0.35), (4.0, 1.95),
    [归一化加速比 $S_i$ \ #tiny(text(fill: muted)[无量纲：$T_"ref,i" / T_"sys,i"$])],
    bg: gold.lighten(91%), c: gold)
  line((4.0, 1.15), (4.6, 1.15), stroke: 0.8pt + gold, mark: arrow(gold))
  boxnode(draw, (4.6, 0.35), (9.4, 1.95),
    [几何平均 \ #tiny[$overline(S)_"geom" = (product S_i)^(1 \/ K)$]],
    bg: white, c: gold)
  line((9.4, 1.15), (10.0, 1.15), stroke: 0.8pt + gold, mark: arrow(gold))
  boxnode(draw, (10.0, 0.35), (17.7, 1.95),
    [#tiny[甲（10, 100）与乙（100, 10）几何平均恒为 1.00 \ #text(fill: bad)[算术平均随基准切换双向误判快 5.05 倍]]],
    bg: white, c: gold)
})
