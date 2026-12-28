// 3.5.4 互连网络与片上网络开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*众核与异构芯片互连的核心矛盾与设计追问*\
      #small[核心扩至十余个乃至上百个时，如何摆脱全局长导线与交叉开关瓶颈，兼顾高吞吐、无死锁与异构服务质量]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、互连拓扑与度量], [*传数据包替拉导线*],
      [节点度直径与对分宽 \ 网格环面与折叠布线 \ 超立方胖树集中网格]),
    (1 * (bw + gap), [二、流控与破环路由], [*虫孔交换与无死锁*],
      [报文数据包与三微片 \ 虫孔流水与信用深度 \ 维序转弯与逃逸通道]),
    (2 * (bw + gap), [三、路由器与虚通道], [*五级流水消队头堵*],
      [路由虚通道开关五级 \ 前瞻路由与投机仲裁 \ 多虚通道隔协议死锁]),
    (3 * (bw + gap), [四、无缓冲与服务质量], [*热土豆偏转与调度*],
      [去输入缓冲省硅面积 \ 偏转活锁与黄金微片 \ 源端限流与端到端保]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([浅缓冲\ 需求], [微结构\ 落地], [能效与\ 异构化])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[向上支撑并行加速与集群网络])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*承接片上总线交叉开关与缓存一致性，贯通众核芯片与数据中心互连*\
      #small[衔接第 3.3 节缓存一致性与第 3.5.3 节交叉开关，服务第 4.2.5 节胖树网络及第 5、8 章加速器互连]],
    new: false, w: 0.85pt)
})
