// 6.2.5 对齐与强化学习后训练开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.06
  let gap = 0.56
  let W = 4 * bw + 3 * gap // 13.92 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*问题起点（承接 6.2.4 监督微调与参数高效微调）*\
      #small[词元级交叉熵模仿学习受限于示范上限且存在暴露偏差，难以直接优化整段回答的有用性、安全性与推理正确率]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、序列决策基础], [*策略梯度与近端优化*],
      [自回归马尔可夫决策建模 \ 广义优势估计抑制高方差 \ 比率截断与散度正则约束]),
    (1 * (bw + gap), [二、人类偏好对齐], [*强化学习与偏好优化*],
      [成对偏好奖励模型拟合 \ 四模型在线循环显存开销 \ 直接偏好优化闭式反解]),
    (2 * (bw + gap), [三、激发深度推理], [*可验证奖励与推理扩展*],
      [规则验证与组相对优势 \ 省去评论家网络减半显存 \ 测试时扩展与多阶段蒸馏]),
    (3 * (bw + gap), [四、迈向外部交互], [*智能体训练与环境设计*],
      [多步工具交互轨迹建模 \ 环境观察词元梯度屏蔽 \ 确定性沙箱与防刷分验证]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([引入\ 偏好], [转向\ 推理], [接入\ 环境])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[驱动推理与智能体系统演进])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接多模态对齐（6.2.6）与分布式后训练及推理系统（8.1.9 与 8.2）*\
      #small[为多模态偏好对齐提供统一目标，并向底层系统提出异构角色共置调度、高吞吐采样滚动与长思维链键值缓存诉求]],
    new: false, w: 0.85pt)
})
