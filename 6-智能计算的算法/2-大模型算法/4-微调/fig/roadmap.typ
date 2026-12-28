// 6.2.4 微调开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.28
  let gap = 0.68
  let W = 3 * bw + 2 * gap  // 14.20 cm

  unit(draw, (0, 5.10), (W, 6.08),
    align(center)[*问题起点（承接 6.1.3 优化器显存账本与 6.2.2 预训练基座）*\
      #small[预训练基座仅续写互联网分布而缺乏指令交互，全参数微调又受困于百 GB 至 TB 级显存门槛与通用知识遗忘]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.10), (bw / 2, 4.46), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、激发指令交互格式], [*监督微调与响应掩码*],
      [多轮对话 ChatML 与工具模板 \ 提示段 -100 损失与梯度屏蔽 \ LIMA 超表面对齐与序列打包 \ 小样本全参微调与灾难性遗忘]),
    (1 * (bw + gap), [二、冻结主干低维适配], [*参数高效微调与量化*],
      [Adapter 与前缀调优推理代价 \ LoRA 低秩更新子空间与缩放 \ 零扰动初始化与原位零开销合并 \ QLoRA 4 比特 NF4 加双重量化]),
    (2 * (bw + gap), [三、精细解耦与无梯度融合], [*微调前沿变体与模型合并*],
      [DoRA 幅度与方向显式解耦 \ PiSSA 奇异值与 AdaLoRA 剪枝 \ LongLoRA 移位稀疏长窗口扩展 \ 任务算术、TIES 与 DARE 合并]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.24), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.82), (x + bw, 3.98),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([显存与遗忘\ 约束驱动], [逼近全参表现\ 与多专长融合])
  for i in range(2) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 2.90), (x_to - 0.04, 2.90), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.42), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 2 * (bw + gap) + bw / 2
  line((x_last, 1.82), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.50), anchor: "east", tiny[纯模仿学习缺乏负样本偏好比较])

  unit(draw, (0, 0.08), (W, 1.15),
    align(center)[*衔接 6.2.5 对齐与强化学习后训练*\
      #small[监督微调强迫拟合陌生事实易诱发幻觉且难以学会拒答与偏好取舍，为偏好优化与强化学习提供初始策略模型]],
    new: false, w: 0.85pt)
})
