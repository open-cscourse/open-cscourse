// 预训练范式从双向掩码/去噪到自回归下一词元预测、上下文学习及连续损失与离散指标度量关系图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左栏 双向掩码与序列去噪
  rect((0, 0.55), (4.40, 5.75), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((2.20, 5.40), anchor: "center", small[*掩码理解与去噪（BERT / T5）*])

  let toks_b = ("词1", "[M]", "词3", "词4")
  for i in range(4) {
    let x0 = 0.30 + i * 0.98
    let is_m = (i == 1)
    unit(draw, (x0, 4.18), (x0 + 0.86, 4.76), tiny[#toks_b.at(i)],
      bg: if is_m { warn.lighten(88%) } else { white },
      c: if is_m { warn } else { ink }, w: 0.75pt)
  }
  line((0.73, 4.18), (1.71, 3.56), stroke: 0.7pt + ink, mark: arrow(ink))
  line((2.69, 4.18), (1.71, 3.56), stroke: 0.7pt + ink, mark: arrow(ink))
  line((3.67, 4.18), (1.71, 3.56), stroke: 0.7pt + ink, mark: arrow(ink))
  unit(draw, (0.72, 2.96), (2.70, 3.54), tiny[还原被遮盖词2], bg: warn.lighten(90%), c: warn, w: 0.75pt)

  unit(draw, (0.22, 0.78), (4.18, 2.68),
    tiny[*监督密度与任务迁移特征*\ 双向编码同时读取左右上下文\ 仅约 $15%$ 遮盖位置回传损失\ 预训练掩码符在微调阶段缺失\ 下游分类或抽取需加专属输出头],
    bg: white, c: ink.lighten(20%), w: 0.75pt)

  // 中栏 因果自回归与上下文少样本提示
  rect((4.68, 0.55), (9.52, 5.75), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((7.10, 5.40), anchor: "center", small(text(fill: accent)[*因果自回归预测（GPT 系列）*]))

  let toks_g = ($x_1$, $x_2$, $x_3$, $x_4$)
  let preds_g = ($hat(x)_2$, $hat(x)_3$, $hat(x)_4$, $hat(x)_5$)
  for i in range(4) {
    let x0 = 5.00 + i * 1.08
    unit(draw, (x0, 4.30), (x0 + 0.86, 4.82), tiny[#toks_g.at(i)], bg: white, c: accent, w: 0.75pt)
    line((x0 + 0.43, 4.30), (x0 + 0.43, 3.82), stroke: 0.75pt + accent, mark: arrow(accent))
    unit(draw, (x0, 3.30), (x0 + 0.86, 3.82), tiny[#preds_g.at(i)], new: true, w: 0.75pt)
  }
  for i in range(3) {
    let xa = 5.43 + i * 1.08
    let xb = 5.43 + (i + 1) * 1.08
    line((xa + 0.43, 4.56), (xb - 0.43, 4.56), stroke: 0.7pt + accent, mark: arrow(accent))
  }

  unit(draw, (4.90, 0.78), (9.30, 3.00),
    tiny[*全位置稠密监督与上下文学习*\ 序列 $100%$ 词元同步回传交叉熵梯度\ 预测后继词迫使隐状态内化知识推理\ 下游无需改结构，拼接示例与思维链\ 统一转化为条件前缀下的自回归续写],
    bg: white, c: accent, w: 0.75pt)

  // 右栏 平滑交叉熵损失与离散指标跃迁
  rect((9.80, 0.55), (W, 5.75), radius: 0.12, stroke: 0.85pt + ink, fill: white)
  content((12.00, 5.40), anchor: "center", small[*连续损失与离散准确率度量*])

  line((10.45, 2.75), (13.85, 2.75), stroke: 0.75pt + ink, mark: arrow(ink))
  line((10.45, 2.75), (10.45, 4.98), stroke: 0.75pt + ink, mark: arrow(ink))
  content((12.15, 2.45), anchor: "center", tiny[算力对数 $log_(10) C$])
  content((10.40, 5.08), anchor: "west", tiny[指标值])

  line((10.60, 4.70), (11.35, 4.28), (12.10, 3.86), (12.85, 3.44), (13.65, 3.02),
    stroke: 1.1pt + accent)
  content((10.65, 3.65), anchor: "west", tiny(text(fill: accent)[交叉熵\ 平滑下降]))

  line((10.60, 2.86), (11.35, 2.89), (12.00, 2.98), (12.45, 3.45), (12.95, 4.35), (13.65, 4.68),
    stroke: (paint: warn, thickness: 1.1pt, dash: "dashed"))
  content((12.48, 4.82), anchor: "center", tiny(text(fill: warn)[整题精确匹配 $p^k$]))

  unit(draw, (10.05, 0.78), (13.95, 2.18),
    tiny[*涌现现象的度量成因*\ 单步词元概率 $p$ 随损失连续改善\ $k$ 步全对概率 $p^k$ 跨临界点陡升],
    bg: warn.lighten(93%), c: warn, w: 0.75pt)

  content((W / 2, 0.18), anchor: "center",
    small[下一词元预测统一了预训练与下游提示接口，底层交叉熵的平滑下降在多步离散指标上映射为宏观跃迁])
})
