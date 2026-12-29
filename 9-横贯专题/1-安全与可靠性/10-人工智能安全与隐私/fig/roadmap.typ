// 9.1.10 人工智能安全与隐私开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.20
  let gap = 0.65
  let W = 3 * bw + 2 * gap  // 13.90 cm

  unit(draw, (0, 5.25), (W, 6.30),
    align(center)[*问题起点（汇合 8.1 与 8.3 大模型训练应用栈及 9.1.1 至 9.1.6 安全与密码学基石）*\
      #small[连续高维梯度空间、指令数据混同单一词元流及海量语料记忆如何引入全新脆弱面并重构边界防护]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.25), (bw / 2, 4.60), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、模型固有脆弱机理], [*大模型安全与越狱攻击*],
      [高维线性内积对抗扰动放大 \ 表层对齐分布与越狱后缀绕过 \ 单一词元通道间接提示注入 \ 预训练与微调休眠后门投毒]),
    (1 * (bw + gap), [二、模型外确定性围栏], [*大模型应用防护与红队*],
      [指令层级训练与双向护栏拦截 \ 最小权限能力凭证与人工门控 \ 特权控制流与数据流双层隔离 \ 自动对抗红队与安全张量加载]),
    (2 * (bw + gap), [三、数据记忆与可证隐私], [*联邦学习与模型隐私*],
      [成员推理与前缀诱导数据提取 \ 明文梯度反演重构本地私密源 \ 联邦成对随机掩码安全聚合 \ 逐样本裁剪 DP-SGD 预算核算]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.34), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.84), (x + bw, 4.08),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([边界\ 外置], [机密\ 闭环])
  for i in range(2) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 2.96), (x_to - 0.04, 2.96), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.45), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 2 * (bw + gap) + bw / 2
  line((x_last, 1.84), (x_last, 1.22), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.16, 1.53), anchor: "east", tiny[收束 9.1 全节安全设计准则])

  unit(draw, (0, 0.10), (W, 1.18),
    align(center)[*9.1 全节收官核心铁律（系统工程确定性围栏协同密码学与统计学可证明隐私）*\
      #small[绝不将安全边界寄托于概率模型的统计顺从，须以外部完全仲裁守护动作完整性、以安全聚合与差分隐私守护个体数据机密性]],
    bg: safe.lighten(92%), c: safe, w: 0.85pt)
})
