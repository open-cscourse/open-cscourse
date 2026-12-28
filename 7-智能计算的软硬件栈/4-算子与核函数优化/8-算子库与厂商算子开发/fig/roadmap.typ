// 7.4.8 算子库与厂商算子开发开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.58
  let W = 4 * bw + 3 * gap  // 14.22 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*问题起点（承接 7.1.4 达芬奇架构与 7.4.1 至 7.4.7 核函数优化）*\
      #small[单核函数原型难以直接应对多变形状与显存调度，非 GPU 专用加速器亦需显式片上存储与异步流水编程范式]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、算子库架构], [*分层解耦与调度*],
      [契约接口与微内核层 \ 启发式过滤与测速缓存 \ 工作区显存与多后端]),
    (1 * (bw + gap), [二、工程验收体系], [*框架接入与验证*],
      [算子分派与反向绑定 \ 混合精度双容差核验 \ 边角形状与整网对齐]),
    (2 * (bw + gap), [三、专用芯片编程], [*达芬奇显式存储*],
      [AI Core 与辅助核分工 \ 全局与局部张量封装 \ 逻辑存储位置与队列]),
    (3 * (bw + gap), [四、异步流水落地], [*三级流水与调试*],
      [多核与核内对齐切分 \ 四步原语乒乓双缓冲 \ 主机模拟与板卡剖析]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([入库\ 验收], [异构\ 落地], [流水\ 调优])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[收束单机软硬件全栈])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*收束第 7 章单机软硬件栈，引出第 8 章分布式训练与推理系统*\
      #small[完成单卡加速器微架构、框架编译与跨厂商算子库闭环，为多机多卡并行训练与高吞吐推理服务奠定算力基石]],
    new: false, w: 0.85pt)
})
