// 测试时计算扩展三维路径与推理模型五阶段训练蒸馏流水线。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  content((8.9, 6.85), anchor: "center", text(fill: blue_fg)[测试时计算扩展的三条互补解码路径])

  box_node(draw, (0.0, 4.4), (5.4, 6.35),
    [并行多路径采样 \ #note[多数投票或结果奖励选优]],
    fg: slate_fg, bg: slate_bg)

  box_node(draw, (6.2, 4.4), (11.6, 6.35),
    [过程奖励树搜索 \ #note[逐段评估推导并提前剪枝]],
    fg: green_fg, bg: green_bg)

  box_node(draw, (12.4, 4.4), (17.8, 6.35),
    [顺序长思维链扩展 \ #note[思考标签内试错与反思回溯]],
    fg: blue_fg, bg: blue_bg)

  content((8.9, 3.55), anchor: "center", text(fill: orange_fg)[工业级推理大模型五阶段后训练与蒸馏路线])

  let bw = 3.16
  let gap = 0.50
  let stages = (
    ([长链冷启动], [微调规范链], slate_fg, slate_bg),
    ([推理强化], [大规模训练], blue_fg, blue_bg),
    ([拒绝采样], [筛优混语料], slate_fg, slate_bg),
    ([全场景对齐], [兼顾安全性], orange_fg, orange_bg),
    ([策略蒸馏], [赋能小模型], green_fg, green_bg),
  )

  for i in range(5) {
    let x = i * (bw + gap)
    let st = stages.at(i)
    box_node(draw, (x, 0.8), (x + bw, 3.0),
      [#st.at(0) \ #note[#st.at(1)]],
      fg: st.at(2), bg: st.at(3))
    if i < 4 {
      line((x + bw, 1.9), (x + bw + gap, 1.9), stroke: 0.85pt + slate_fg, mark: arrow(slate_fg))
    }
  }
})
