// 1.2.6 模拟器与仿真开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*核心追问与工程矛盾*\
      #small[如何在真实芯片回片前或缺乏物理探针时，用软件模型兼顾高速功能执行与高精微结构时序评估]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、研发刚需与谱系], [*左移验证与权衡*],
      [芯片回片前软硬协同 \ 非侵入探针确定重放 \ 速度与时序精度谱系]),
    (1 * (bw + gap), [二、指令集功能模拟], [*解释循环与状态*],
      [教学工具与参考模型 \ 寄存器与稀疏页内存 \ 位域译码与系统调用]),
    (2 * (bw + gap), [三、全系统与即时编译], [*软快表与块编译*],
      [软快表外设虚拟中断 \ 中间表示即时编译块 \ 块链接消除调度往返]),
    (3 * (bw + gap), [四、全平台与评估法], [*事件驱动与采样*],
      [事件队列异步核与簇 \ 踪迹驱动与执行驱动 \ 向量聚类预热采样法]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([状态\ 建模], [提速\ 全栈], [时序\ 评估])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[支撑软硬件协同实验])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*贯通全书系统研发与性能剖析主线*\
      #small[支撑汇编编译实验（第 2 章）、处理器微结构（第 3 章）、内核移植（第 4 章）与智能加速器评估（第 7 章）]],
    new: false, w: 0.85pt)
})
