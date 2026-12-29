// 9.2.1 算法公平性不可兼得定理与开放权重模型治理权衡示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽 14.00 cm，左半区 0..6.70，右半区 7.20..14.00
  content((3.35, 6.25), anchor: "center", small(text(fill: purple)[*（a）基础阳性率差异下的公平性数学张力*]))
  content((10.60, 6.25), anchor: "center", small(text(fill: accent)[*（b）大模型发布模式治理与工程师伦理责任*]))

  unit(draw, (0.0, 4.72), (6.70, 5.82),
    tiny[*现实前提（两群体基础阳性率不等且预测非完美）*\ 群体 A 与群体 B 真实阳性比例 $pi_A != pi_B$，且分类器存在误差],
    bg: grey.lighten(25%), c: ink, w: 0.8pt)

  line((1.60, 4.72), (1.60, 4.18), stroke: 0.8pt + purple, mark: arrow(purple))
  line((5.10, 4.72), (5.10, 4.18), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (0.0, 2.48), (3.20, 4.15),
    tiny[*预测校准性*\ （Calibration）\ 同分者真实阳性率同\ $"PPV"_A = "PPV"_B = p$],
    bg: purple.lighten(91%), c: purple, w: 0.85pt)

  unit(draw, (3.50, 2.48), (6.70, 4.15),
    tiny[*均等赔率*\ （Equalized Odds）\ 误报率与漏报率均同\ $"FPR"_A = "FPR"_B$\ $"FNR"_A = "FNR"_B$],
    new: true, w: 0.85pt)

  line((1.60, 2.48), (2.70, 1.88), stroke: 0.8pt + warn, mark: arrow(warn))
  line((5.10, 2.48), (4.00, 1.88), stroke: 0.8pt + warn, mark: arrow(warn))

  unit(draw, (0.0, 0.08), (6.70, 1.85),
    tiny[*Chouldechova 恒等式揭示不可兼得定理*\ $"FPR"_g = (pi_g / (1 - pi_g)) dot ((1 - "PPV"_g) / "PPV"_g) dot (1 - "FNR"_g)$\ 若 $pi_A != pi_B$ 且 $"PPV"_A = "PPV"_B < 1$，误报与漏报无法同相等],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  // 右半区
  unit(draw, (7.20, 4.00), (10.42, 5.82),
    tiny[*开放权重模型特点*\ 外部独立审计偏见\ 赋能学界防算力垄断\ 发出后难撤回滥用],
    bg: safe.lighten(91%), c: safe, w: 0.85pt)

  unit(draw, (10.78, 4.00), (14.00, 5.82),
    tiny[*闭源接口模式特点*\ 集中实施实时护栏\ 发现漏洞可热修补\ 外部难核查内偏差],
    bg: gold.lighten(91%), c: gold, w: 0.85pt)

  line((8.81, 4.00), (9.90, 3.35), stroke: 0.8pt + ink, mark: arrow(ink))
  line((12.39, 4.00), (11.30, 3.35), stroke: 0.8pt + ink, mark: arrow(ink))

  unit(draw, (7.20, 1.98), (14.00, 3.32),
    tiny[*分级风险治理机制*\ 按危险任务等级开展红队评测、数据溯源卡与集群合规审计],
    new: true, w: 0.85pt)

  line((10.60, 1.98), (10.60, 1.44), stroke: 0.8pt + safe, mark: arrow(safe))

  unit(draw, (7.20, 0.08), (14.00, 1.40),
    tiny[*系统工程师三大职业伦理底线*\ 隐私最小收集、高风险决策保留人工追责、保障无障碍可及性],
    bg: safe.lighten(92%), c: safe, w: 0.85pt)
})
