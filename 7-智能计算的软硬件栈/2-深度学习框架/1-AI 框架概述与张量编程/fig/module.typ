// 神经网络模块的树状嵌套组织、内部两类状态（参数与缓冲区）以及与优化器的衔接关系。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.0

  // 左侧大框：整张网络模块（树状嵌套容器）
  rect((0, 0.9), (9.35, 6.25), radius: 0.14, stroke: 1.0pt + accent, fill: accent.lighten(95%))
  content((4.68, 5.95), anchor: "center", text(fill: accent)[*整张网络模块（Model，支持树状递归嵌套）*])

  // 子模块 1：全连接层（仅含参数）
  rect((0.35, 3.85), (4.5, 5.55), radius: 0.1, stroke: 0.8pt + ink, fill: white)
  content((2.42, 5.30), anchor: "center", small[*全连接层子模块（Linear）*])
  unit(draw, (0.55, 4.72), (4.3, 5.10), tiny[前向计算（线性变换与加偏置）], new: false, w: 0.6pt)
  unit(draw, (0.55, 4.02), (4.3, 4.58), tiny(text(fill: accent)[*参数（Parameter）*\ 权重与偏置，参与梯度更新]), new: true, w: 0.75pt)

  // 子模块 2：批归一化层（同时含参数与缓冲区）
  rect((4.85, 3.85), (9.0, 5.55), radius: 0.1, stroke: 0.8pt + ink, fill: white)
  content((6.92, 5.30), anchor: "center", small[*批归一化层子模块（BatchNorm）*])
  unit(draw, (5.05, 4.72), (8.8, 5.10), tiny(text(fill: accent)[*参数*（缩放与平移，梯度更新）]), new: true, w: 0.75pt)
  unit(draw, (5.05, 4.02), (8.8, 4.58), tiny(text(fill: warn)[*缓冲区（Buffer）*\ 滑动均值与方差，非梯度更新供推理]), bg: warn.lighten(92%), c: warn, w: 0.75pt)

  // 下排：子模块嵌套示例（残差块）与损失函数模块
  rect((0.35, 1.85), (4.5, 3.45), radius: 0.1, stroke: 0.8pt + ink, fill: white)
  content((2.42, 3.20), anchor: "center", small[*复合子模块（如残差块）*])
  unit(draw, (0.55, 2.58), (2.32, 2.98), tiny[卷积子模块], new: false, w: 0.6pt)
  unit(draw, (2.52, 2.58), (4.30, 2.98), tiny[归一化子模块], new: false, w: 0.6pt)
  content((2.42, 2.18), anchor: "center", tiny[子模块可继续嵌套，构成层级树])

  rect((4.85, 1.85), (9.0, 3.45), radius: 0.1, stroke: 0.8pt + ink, fill: white)
  content((6.92, 3.20), anchor: "center", small[*损失函数模块（Loss）*])
  unit(draw, (5.05, 2.08), (8.8, 2.95),
    tiny[接口与网络模块统一\ 接收模型预测结果与样本真实标签\ 计算并输出标量损失值],
    new: false, w: 0.6pt)

  // 模块树底部统一操作说明条
  unit(draw, (0.35, 1.12), (9.0, 1.62),
    tiny[`Module.to(device)` 同步迁移参数与缓冲区；`state_dict` 保存参数与持久化缓冲区],
    bg: white, c: accent, w: 0.65pt)

  // 右侧：优化器（与模块并列协作）
  rect((10.55, 2.15), (W, 5.25), radius: 0.12, stroke: 1.0pt + ink, fill: grey)
  content((12.28, 4.92), anchor: "center", [*优化器（Optimizer）*])
  unit(draw, (10.8, 3.80), (13.75, 4.62),
    tiny[独立维护更新规则与\ 优化器状态（动量、一二阶矩）],
    bg: white, c: ink, w: 0.65pt)
  unit(draw, (10.8, 2.40), (13.75, 3.55),
    tiny[依据各参数梯度\ 执行参数原地更新\ 与模块结构相互解耦],
    bg: white, c: accent, w: 0.75pt)

  // 连接箭头 1：模块树 → 优化器（自动汇总参数列表）
  line((9.35, 4.30), (10.55, 4.30), stroke: 0.9pt + accent, mark: arrow(accent))
  content((9.95, 4.72), anchor: "center", align(center, tiny(text(fill: accent)[遍历子树\ 汇总参数])))

  // 连接箭头 2：优化器 → 模块树（按梯度更新参数）
  line((10.55, 3.00), (9.35, 3.00), stroke: 0.9pt + ink, mark: arrow(ink))
  content((9.95, 2.55), anchor: "center", align(center, tiny[按梯度\ 更新参数]))

  // 底部图注式图例条
  content((W / 2, 0.35), anchor: "center",
    small[蓝色为经梯度更新的可训练参数，红色为不经梯度更新的模块缓冲区；优化器在功能上与模块并列协作])
})
