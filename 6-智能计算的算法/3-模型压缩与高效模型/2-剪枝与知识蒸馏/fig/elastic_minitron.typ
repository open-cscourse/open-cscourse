// 弹性嵌套子网与剪枝加轻量恢复蒸馏衍生多尺寸模型族流程图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽 14.20 cm

  // 阶段 1 预训练全尺寸大模型或超网络
  unit(draw, (0.0, 0.55), (3.10, 5.10),
    align(center)[*预训练全尺寸网*\
      #v(4pt)
      #tiny[层深 $L$ 层结构 \ 隐藏维 $d_"model"$ \ 注意力头数 $N_h$ \ 前馈中间维 $d_"ff"$ \ \ 承担一次预训练 \ 沉淀通用表征]],
    new: false, w: 0.85pt)

  line((3.10, 2.82), (3.65, 2.82), stroke: 0.85pt + accent, mark: arrow(accent))

  // 阶段 2 激活重要性排序与双维结构化嵌套切分
  rect((3.65, 0.55), (8.35, 5.10), radius: 0.12, fill: accent.lighten(94%), stroke: 0.9pt + accent)
  content((6.00, 4.74), anchor: "center", text(fill: accent)[*校准重要性排序与嵌套结构裁剪*])

  unit(draw, (3.88, 2.95), (8.12, 4.38),
    align(center)[*层深维裁剪（Depth）*\
      #tiny[评估去层前后输出相似度或困惑度 \ 整层剔除冗余度高的中后段网络层]],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (3.88, 0.80), (8.12, 2.68),
    align(center)[*宽度维嵌套切片（Width）*\
      #tiny[按校准激活范数重排通道、头与神经元 \ 按前缀切片抽取 $W_"up" [: d', :]$ \ 保持完整稠密结构，无需稀疏掩码]],
    bg: white, c: accent, w: 0.75pt)

  line((8.35, 2.82), (8.88, 2.82), stroke: 0.85pt + accent, mark: arrow(accent))

  // 阶段 3 轻量知识蒸馏恢复
  unit(draw, (8.88, 1.35), (11.28, 4.15),
    align(center)[*轻量蒸馏恢复*\
      #v(3pt)
      #tiny[原大模型充当教师 \ 仅用极小比例词元 \ 软标签分布对齐 \ 快速弥合裁剪误差]],
    bg: warn.lighten(93%), c: warn, w: 0.85pt)

  // 阶段 4 多算力终端模型族
  line((11.28, 3.60), (11.82, 4.25), stroke: 0.8pt + ok_col, mark: arrow(ok_col))
  line((11.28, 2.75), (11.82, 2.75), stroke: 0.8pt + ok_col, mark: arrow(ok_col))
  line((11.28, 1.90), (11.82, 1.25), stroke: 0.8pt + ok_col, mark: arrow(ok_col))

  unit(draw, (11.82, 3.75), (14.10, 4.95),
    align(center)[#text(fill: ok_col)[*云端高吞吐子网*] \ #tiny[例如 8B 稠密模型]],
    bg: ok_col.lighten(92%), c: ok_col, w: 0.75pt)
  unit(draw, (11.82, 2.15), (14.10, 3.35),
    align(center)[#text(fill: ok_col)[*工作站与车载网*] \ #tiny[例如 4B 稠密模型]],
    bg: ok_col.lighten(92%), c: ok_col, w: 0.75pt)
  unit(draw, (11.82, 0.55), (14.10, 1.75),
    align(center)[#text(fill: ok_col)[*手机端侧紧凑网*] \ #tiny[例如 1.5B 稠密模型]],
    bg: ok_col.lighten(92%), c: ok_col, w: 0.75pt)
})
