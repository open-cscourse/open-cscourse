// 6.3.2 剪枝与知识蒸馏开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.08
  let gap = 0.56
  let W = 4 * bw + 3 * gap  // 14.00 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*问题起点（承接 6.3.1 低比特量化）*\
      #small[量化缩减单参数位宽，过参数化网络仍含海量冗余连接与子结构，且紧凑小模型直接从头训练泛化受限]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、粒度与准则], [*稀疏形态与泰勒展开*],
      [非结构化与 2 比 4 稀疏 \ 通道结构化稠密收缩 \ 零阶一阶与海森二阶]),
    (1 * (bw + gap), [二、配比与流水], [*逐层敏感度与深压缩*],
      [逐层剪枝率自动搜索 \ 迭代微调与彩票假说 \ 剪枝量化霍夫曼协同]),
    (2 * (bw + gap), [三、大模型演进], [*免重训剪枝与弹性网*],
      [二阶补偿与激活感知 \ SparseGPT 与 Wanda \ 嵌套弹性裁剪模型族]),
    (3 * (bw + gap), [四、知识迁移], [*软标签与大模型蒸馏*],
      [高温暗知识与梯度补偿 \ 中间特征与自蒸馏范式 \ 策略内纠偏与推理蒸馏]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([整网\ 压缩], [规模\ 跃迁], [精度\ 恢复])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[协同高效架构与底层稀疏核函数])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接 6.3.3 至 6.3.5 高效架构搜索与 7.4.7 稀疏核函数*\
      #small[结构化裁剪与蒸馏支撑高效网络设计及一次训练超网搜索，半结构化稀疏依托底层张量核心兑现吞吐加速]],
    new: false, w: 0.85pt)
})
