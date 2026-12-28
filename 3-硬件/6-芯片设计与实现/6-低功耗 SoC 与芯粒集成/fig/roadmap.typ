// 3.6.6 低功耗 SoC 与芯粒集成开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 6.02),
    align(center)[*跨越单片功耗墙与光刻掩膜版极限的系统级芯片设计核心追问*\
      #small[如何在严苛电池与散热预算下协同异构加速、近阈值电路、多电源域关断与芯粒三维集成]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、异构 SoC 集群], [*大小核与专用加速*],
      [大小核异构处理器簇 \ 加速器摊销指令控制税 \ 一致性与流式分级互连]),
    (1 * (bw + gap), [二、近阈值与存储], [*最低能量点与 SRAM*],
      [动态平方律与漏电积分 \ 近阈值最低每操作能量 \ 涨落敏感与低压辅助]),
    (2 * (bw + gap), [三、多电源域管理], [*UPF 与软硬件闭环*],
      [门控时钟与头开关断电 \ 隔离、电平转换与保持 \ DVFS 与休眠状态协同]),
    (3 * (bw + gap), [四、芯粒与三维封装], [*异构解耦与混合键合*],
      [掩膜版极限与工艺解耦 \ 硅中介层与铜混合键合 \ UCIe 栈与热阻良率]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([压降\ 电压], [按域\ 关断], [跨片\ 扩展])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[收束硬件全栈并支撑上层系统])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*收束第 3 章硬件架构与芯片实现脉络，向上支撑操作系统调度与智能算力集群*\
      #small[承接第 3.5 节互连与第 3.6.4 至 3.6.5 节物理实现良率，衔接第 4.1 节电源调度与第 8 章算力系统]],
    new: false, w: 0.85pt)
})
