// 6.2.5 训练期扩展对比测试时计算扩展及推理大模型五阶段演进路线图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.98

  // 上半幅：二维扩展轴对比
  rect((0, 3.45), (W, 6.55), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((W / 2, 6.25), anchor: "center",
    small[*大模型智能提升的双重计算扩展维度（训练期算力扩展与测试时思考算力扩展）*])

  unit(draw, (0.25, 3.68), (5.85, 5.92),
    [*训练期算力扩展（Train-Time）* \
      #tiny[预训练扩大参数规模与万亿词元语料 \
        强化后训练扩大采样轮数与难题覆盖 \
        知识与推理启发式沉淀进静态模型权重 \
        单词元前向开销恒定但深度受层数制约]],
    bg: white)

  unit(draw, (6.40, 3.68), (13.73, 5.92),
    [*测试时计算扩展（Test-Time Scaling）* \
      #tiny[*并行采样*  独立采样 $N$ 条轨迹做多数投票或结果选优 \
        *顺序深度*  在思考标签内拉长推理链，动态分配回溯验算预算 \
        *过程搜索*  用过程奖励模型（PRM）逐段打分并配合树搜索剪枝]],
    new: true, w: 0.9pt)

  line((5.85, 4.80), (6.40, 4.80), stroke: 0.9pt + accent, mark: arrow(accent))

  // 下半幅：推理模型多阶段训练与蒸馏路线
  rect((0, 0.10), (W, 3.18), radius: 0.12, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((W / 2, 2.88), anchor: "center",
    small(text(fill: accent)[*推理大模型多阶段训练与策略蒸馏演进路线（以 DeepSeek-R1 路线为代表）*]))

  let bw = 2.46
  let gap = 0.35
  let stages = (
    ([阶段一  长链冷启动], [数千条规范反思\ 长链微调预训练座\ 稳住可读性与格式], false),
    ([阶段二  推理强化], [数学代码逻辑任务\ 大规模 GRPO 训练\ 涌现自检回溯行为], true),
    ([阶段三  拒绝采样], [筛出高分推理轨迹\ 混合通用写作问答\ 重建综合微调语料], false),
    ([阶段四  全场景对齐], [联合规则验证奖励\ 与人类偏好奖励\ 兼顾推理有用安全], true),
    ([阶段五  策略蒸馏], [用高质长思维链\ 微调轻量稠密模型\ 低成本迁移推理力], false),
  )

  for i in range(5) {
    let x = 0.14 + i * (bw + gap)
    let st = stages.at(i)
    unit(draw, (x, 0.72), (x + bw, 2.55),
      [#small[*#st.at(0)*] \ #tiny[#st.at(1)]],
      new: st.at(2), bg: if st.at(2) { none } else { white })
    if i < 4 {
      line((x + bw + 0.02, 1.63), (x + bw + gap - 0.02, 1.63),
        stroke: 0.85pt + accent, mark: arrow(accent))
    }
  }

  content((W / 2, 0.38), anchor: "center",
    tiny[*注*  零冷启动直接在基座上运行大规模可验证强化学习（R1-Zero）亦可自发涌现反思回溯，冷启动旨在改善可读性])
})
