// 9.2.1 计算系统全生命周期碳足迹构成与杰文斯效率反弹机理示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽 14.00 cm，左半区 0..6.70，右半区 7.20..14.00
  content((3.35, 6.25), anchor: "center", small(text(fill: accent)[*（a）服务器与集群全生命周期碳足迹构成*]))
  content((10.60, 6.25), anchor: "center", small(text(fill: warn)[*（b）算力效率提升与杰文斯悖论反弹链路*]))

  unit(draw, (0.0, 3.95), (3.18, 5.82),
    tiny[*隐含制造碳 $C_"emb"$*\ 极紫外晶圆光刻\ HBM 先进封装堆叠\ 主板机柜制造运输\ 出厂前一次性凝固],
    bg: purple.lighten(91%), c: purple, w: 0.85pt)

  unit(draw, (3.52, 3.95), (6.70, 5.82),
    tiny[*运行碳排放 $C_"op"$*\ 计算设备功耗 $P_"IT"$\ 乘数据中心 $"PUE"$\ 乘电网碳强 $I_"grid"$\ 随服役时长 $L$ 累加],
    bg: accent.lighten(89%), c: accent, w: 0.85pt)

  line((1.59, 3.95), (2.60, 3.38), stroke: 0.8pt + purple, mark: arrow(purple))
  line((5.11, 3.95), (4.10, 3.38), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.25, 2.15), (6.45, 3.35),
    tiny[*全周期年均碳成本核算*\ $C_"annual" (L) = C_"emb" / L + P_"IT" dot "PUE" dot H dot I_"grid"$],
    bg: gold.lighten(91%), c: gold, w: 0.85pt)

  line((3.35, 2.15), (3.35, 1.62), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (0.0, 0.08), (6.70, 1.58),
    tiny[*绿电转型下的硬件换代约束*\ 绿电占比越高则 $I_"grid"$ 越低，隐含制造碳占比越突出\ 累计运行节碳须超过新购设备 $C_"emb,new"$ 换代才净减排],
    bg: safe.lighten(92%), c: safe, w: 0.8pt)

  // 右半区
  unit(draw, (7.20, 4.72), (14.00, 5.82),
    tiny[*软硬件协同令单任务能效提升 $gamma$ 倍*\ 单位推理能耗降至原来的 $1 / gamma$，边际调用成本显著下降],
    new: true, w: 0.85pt)

  line((10.60, 4.72), (10.60, 4.18), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (7.20, 2.98), (14.00, 4.15),
    tiny[*潜在弹性需求按 $D_"new" / D_"old" = gamma^epsilon$ 扩张*\ 解锁长思维链采样、全天候自主智能体与实时生成负载],
    bg: gold.lighten(91%), c: gold, w: 0.85pt)

  line((8.95, 2.98), (8.82, 2.32), stroke: 0.8pt + safe, mark: arrow(safe))
  line((12.25, 2.98), (12.38, 2.32), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (7.20, 0.08), (10.42, 2.28),
    tiny[*非弹性需求（$0 < epsilon < 1$）*\ 总能耗比 $gamma^(epsilon - 1) < 1$\ 效率红利部分被抵消\ 全系统总能耗仍净下降],
    bg: safe.lighten(92%), c: safe, w: 0.85pt)

  unit(draw, (10.78, 0.08), (14.00, 2.28),
    tiny[*杰文斯反弹（$epsilon > 1$）*\ 总能耗比 $gamma^(epsilon - 1) > 1$\ 算力规模增速超能效增速\ 全社会总能耗不降反升],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)
})
