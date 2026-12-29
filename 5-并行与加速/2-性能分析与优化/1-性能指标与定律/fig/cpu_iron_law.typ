// 5.2.1 处理器性能铁律三因子分解与跨层权衡关系。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 顶部三因子乘积分解
  boxnode(draw, (0.0, 5.2), (3.4, 6.9),
    [处理器时间 \ #small(text(fill: muted)[$"CPU Time"$])],
    bg: grey.lighten(35%), c: ink)

  content((3.85, 6.05), anchor: "center", [$=$])

  boxnode(draw, (4.3, 5.2), (8.1, 6.9),
    [动态指令数 $"IC"$ \ #tiny(text(fill: accent)[程序实际执行指令条数])],
    bg: accent.lighten(90%), c: accent)

  content((8.55, 6.05), anchor: "center", [$times$])

  boxnode(draw, (9.0, 5.2), (12.8, 6.9),
    [每指令周期 $"CPI"$ \ #tiny(text(fill: okcol)[$"CPI" = 1 / "IPC"$])],
    bg: okcol.lighten(90%), c: okcol)

  content((13.25, 6.05), anchor: "center", [$times$])

  boxnode(draw, (13.7, 5.2), (17.5, 6.9),
    [时钟周期 $T_"clk"$ \ #tiny(text(fill: gold)[$T_"clk" = 1 / f_"clk"$])],
    bg: gold.lighten(90%), c: gold)

  // 下排三层设计机制与反向拉扯权衡
  boxnode(draw, (0.4, 0.6), (5.5, 3.3),
    [指令集与编译器 \ #v(2pt)
     #tiny[复杂指令或内联可减少 $"IC"$ \ 但访存与译码可能推高 $"CPI"$]],
    bg: white, c: accent)

  boxnode(draw, (6.2, 0.6), (11.3, 3.3),
    [流水与乱序微架构 \ #v(2pt)
     #tiny[加深流水级能缩短 $T_"clk"$ \ 但分支冲刷会抬升平均 $"CPI"$]],
    bg: white, c: okcol)

  boxnode(draw, (12.0, 0.6), (17.1, 3.3),
    [电路工艺与缓存 \ #v(2pt)
     #tiny[扩大缓存可降低缺失 $"CPI"$ \ 但译码变长会拖慢周期 $T_"clk"$]],
    bg: white, c: gold)

  // 纵向关联箭头
  line((6.2, 5.2), (3.2, 3.3), stroke: 0.75pt + accent, mark: arrow(accent))
  line((10.9, 5.2), (8.75, 3.3), stroke: 0.75pt + okcol, mark: arrow(okcol))
  line((15.6, 5.2), (14.55, 3.3), stroke: 0.75pt + gold, mark: arrow(gold))

  // 横向双向权衡连线
  line((5.5, 1.95), (6.2, 1.95), stroke: 0.75pt + bad, mark: biarrow(bad))
  line((11.3, 1.95), (12.0, 1.95), stroke: 0.75pt + bad, mark: biarrow(bad))
  content((8.75, 0.12), anchor: "center", tiny(text(fill: bad)[单改一层常致另一因子反向劣化，优化须核算三因子乘积]))
})
