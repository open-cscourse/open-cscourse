// 8.3.4 大模型自动裁判三大固有偏见与去偏校准流水线图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左栏 三大固有系统性偏见 (x: 0.0..4.35, y: 0.0..7.35)
  rect((0.0, 0.0), (4.35, 7.35), radius: 0.12, fill: soft, stroke: 0.8pt + warn)
  content((2.17, 6.96), anchor: "center", text(weight: "bold", fill: warn, [1. 自动裁判三大固有偏见]))

  unit(draw, (0.20, 5.15), (4.15, 6.52), bg: white, c: warn, [
    #small[*位置偏见（Position Bias）*]\
    #tiny[倾向判定排在首位的候选获胜\ 调换次序常出现矛盾胜负翻转]
  ])
  unit(draw, (0.20, 3.45), (4.15, 4.82), bg: white, c: warn, [
    #small[*冗长偏见（Verbosity Bias）*]\
    #tiny[偏爱排版花哨与长篇膨胀回答\ 诱使模型堆砌废话刷高表面分]
  ])
  unit(draw, (0.20, 1.75), (4.15, 3.12), bg: white, c: warn, [
    #small[*自我偏好偏见（同源偏好）*]\
    #tiny[偏爱与自身同源模型的行文风\ 单一裁判易系统高估同系模型]
  ])
  unit(draw, (0.20, 0.24), (4.15, 1.38), bg: warn.lighten(90%), c: warn, [
    #tiny[*失真后果*\ 未校准原始胜率误导选型与对齐]
  ])

  // 左到中连接箭头
  line((4.35, 5.83), (4.76, 5.83), stroke: 0.8pt + ink, mark: arrow(ink))
  line((4.35, 4.13), (4.76, 4.13), stroke: 0.8pt + ink, mark: arrow(ink))
  line((4.35, 2.43), (4.76, 2.43), stroke: 0.8pt + ink, mark: arrow(ink))

  // 中栏 结构化消偏与统计校正流水线 (x: 4.76..9.88, y: 0.0..7.35)
  rect((4.76, 0.0), (9.88, 7.35), radius: 0.12, fill: soft, stroke: 0.8pt + accent)
  content((7.32, 6.96), anchor: "center", text(weight: "bold", fill: accent, [2. 结构化消偏与反事实统计校正]))

  unit(draw, (4.98, 5.15), (9.66, 6.52), bg: white, c: accent, [
    #small[*正反双向位置交换抵消*]\
    #tiny[先后按 `(A, B)` 与 `(B, A)` 独立评判\ 矛盾翻转折算平局 $y_i = 0.5 (s_"fwd" + s_"rev")$]
  ])
  unit(draw, (4.98, 3.45), (9.66, 4.82), bg: white, c: amb, [
    #small[*长度控制胜率（LC-WinRate）*]\
    #tiny[回归拟合 $sigma(theta_0 + theta_L z(Delta L))$ 剥离字数\ 置反事实等长 $Delta L = 0$ 提取净胜率 $sigma(theta_0)$]
  ])
  unit(draw, (4.98, 1.75), (9.66, 3.12), bg: white, c: purp, [
    #small[*细粒度量表与异源裁判委员会*]\
    #tiny[按事实、逻辑与简洁度列 `Rubric` 判据\ 多家族异源模型交叉评审抑制同源偏好]
  ])
  unit(draw, (4.98, 0.24), (9.66, 1.38), bg: accent.lighten(90%), c: accent, [
    #tiny[*统计收益*\ 低成本高吞吐下逼近人类竞技场排序信度]
  ])

  // 中到右连接箭头
  line((9.88, 4.95), (10.30, 4.95), stroke: 0.85pt + okc, mark: arrow(okc))
  line((10.30, 2.30), (9.88, 2.30), stroke: 0.85pt + amb, mark: arrow(amb))

  // 右栏 人工金标抽样校准闭环 (x: 10.30..14.20, y: 0.0..7.35)
  rect((10.30, 0.0), (14.20, 7.35), radius: 0.12, fill: soft, stroke: 0.8pt + okc)
  content((12.25, 6.96), anchor: "center", text(weight: "bold", fill: okc, [3. 人工金标校准闭环]))

  unit(draw, (10.50, 3.98), (14.00, 6.52), bg: white, c: okc, [
    #small[*双盲专家金标锚点集*]\
    #tiny[定期分层抽样真实评测对局\ 核算人机 `Kappa` 一致信度\ 审计专业长尾领域评判盲区\ 动态修正评分量表与斜率项]
  ])

  line((12.25, 3.98), (12.25, 3.32), stroke: 0.8pt + okc, mark: arrow(okc))

  unit(draw, (10.50, 0.24), (14.00, 3.32), bg: okc.lighten(90%), c: okc, [
    #small[*高可信自动评测输出*]\
    #tiny[输出去偏胜率与置信区间\ 支撑高频研发检查点选型\ 供给后训练 `RLAIF` 洁净信号\ 阻断刷字数与排位投机捷径]
  ])
})
