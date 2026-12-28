// 高温软标签响应蒸馏、中间特征投影蒸馏与策略内序列纠偏蒸馏架构图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽 14.10 cm

  // 输入框
  unit(draw, (0.0, 2.55), (1.75, 4.85),
    align(center)[*输入样本*\ #tiny[图像块或 \ 词元序列 $x$]],
    new: false, w: 0.85pt)

  // 教师分支（上）
  line((1.75, 4.25), (2.25, 4.65), stroke: 0.85pt + ink, mark: arrow(ink))
  unit(draw, (2.25, 4.10), (6.25, 5.35),
    align(center)[*高容量教师（参数冻结）*\
      #tiny[深层表征 $h^((t))$ 与对数几率 $z^((t))$]],
    bg: grey.lighten(35%), c: ink, w: 0.85pt)

  // 学生分支（中下）
  line((1.75, 3.15), (2.25, 2.70), stroke: 0.85pt + accent, mark: arrow(accent))
  unit(draw, (2.25, 1.95), (6.25, 3.25),
    align(center)[#text(fill: accent)[*紧凑学生（梯度更新）*]\
      #tiny[窄维表征 $h^((s))$ 与对数几率 $z^((s))$]],
    new: true, w: 0.9pt)

  // 中间特征投影对齐
  line((4.22, 4.10), (4.22, 3.25), stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: (start: "stealth", end: "stealth", fill: warn, scale: 0.65))
  unit(draw, (4.48, 3.38), (7.68, 3.98),
    tiny(text(fill: warn)[*特征蒸馏* $norm(h^((t)) - g_phi (h^((s))))_2^2$]),
    bg: warn.lighten(93%), c: warn, w: 0.7pt)

  // 高温软化输出与 KL 蒸馏损失
  line((6.25, 4.72), (7.85, 4.72), stroke: 0.85pt + ink, mark: arrow(ink))
  unit(draw, (7.85, 4.12), (10.85, 5.35),
    align(center)[*高温软标签 $p^((t))(T)$*\
      #tiny[$"Softmax"(z^((t)) \/ T), space T > 1$ \ 暴露类间相似暗知识]],
    bg: grey.lighten(35%), c: ink, w: 0.8pt)

  line((6.25, 2.60), (7.85, 2.60), stroke: 0.85pt + accent, mark: arrow(accent))
  unit(draw, (7.85, 1.95), (10.85, 3.20),
    align(center)[#text(fill: accent)[*学生软输出 $p^((s))(T)$*]\
      #tiny[$"Softmax"(z^((s)) \/ T)$ 与硬预测]],
    new: true, w: 0.8pt)

  line((10.85, 4.65), (11.30, 4.10), stroke: 0.85pt + ok_col, mark: arrow(ok_col))
  line((10.85, 2.75), (11.30, 3.30), stroke: 0.85pt + ok_col, mark: arrow(ok_col))

  unit(draw, (11.30, 1.95), (14.05, 5.35),
    align(center)[#text(fill: ok_col)[*联合蒸馏损失*]\
      #v(3pt)
      #tiny[软标签散度乘 $T^2$ \ $alpha T^2 "KL"(p^((t)) \| p^((s)))$ \ 抵消 $1 \/ T^2$ 梯度衰减 \ \ 叠加硬标签交叉熵 \ $(1 - alpha) cal(L)_"CE"$]],
    bg: ok_col.lighten(92%), c: ok_col, w: 0.85pt)

  // 底部语言模型策略内蒸馏补充条（严格控宽严防横向溢出）
  unit(draw, (0.0, 0.15), (14.05, 1.58),
    align(center)[*自回归大语言模型序列蒸馏演进*\
      #tiny[离线教师语料易致训练与推理前缀失配，*策略内蒸馏*让学生按自身分布采样 $y tilde q_theta (dot | x)$ 并由教师逐词元即时纠偏 \ 配合聚焦主峰的*反向 KL 散度*与*长思维链推理轨迹蒸馏*，将复杂多步演绎表现迁移至端侧轻量模型]],
    bg: accent.lighten(95%), c: accent, w: 0.8pt)
})
