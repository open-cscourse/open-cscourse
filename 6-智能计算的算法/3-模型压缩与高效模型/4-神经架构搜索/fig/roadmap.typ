// 6.3.4 神经架构搜索开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.34
  let gap = 0.56
  let W = 3 * bw + 2 * gap  // 14.14 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*问题起点（承接 6.3.1 至 6.3.3）*\
      #small[手工设计轻量网络依赖专家漫长试错且难以跨硬件迁移，朴素自动搜索又面临数千加速卡天算力高墙]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、确立寻优框架], [*三要素与搜索策略*],
      [宏观链式与微观单元空间 \ 强化学习与老化进化采样 \ DARTS 连续松弛双层优化 \ 通道与分辨率掩码松弛]),
    (1 * (bw + gap), [二、突破评估算力墙], [*评估加速与共享超网*],
      [早停外推与网络态射继承 \ 权重共享单路径均匀采样 \ 一次训练全能网渐进收缩 \ 免训练零样本代理初筛]),
    (2 * (bw + gap), [三、对齐目标真机], [*硬件感知与帕累托前沿*],
      [真机延迟与峰值内存入环 \ 逐层延迟查找表与预测器 \ ProxylessNAS 双路径门控 \ 多目标帕累托异构定制]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([共享\ 提速], [硬件\ 闭环])
  for i in range(2) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 2.88), (x_to - 0.04, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 2 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[注入微控制器片上内存硬边界])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接 6.3.5 微型机器学习与端侧学习*\
      #small[硬件感知架构搜索结合千字节级片上静态内存硬约束，直接支撑 MCUNet 等极低资源端侧智能系统设计]],
    new: false, w: 0.85pt)
})
