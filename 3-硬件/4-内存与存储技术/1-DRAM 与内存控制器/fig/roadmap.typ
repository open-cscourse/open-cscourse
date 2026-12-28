// 3.4.1 DRAM 与内存控制器开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*主存系统的核心矛盾与设计追问*\
      #small[微米级易漏电单电容阵列如何依托多级并行与智能控制器同时兑现百吉字节容量、高带宽、低延迟与服务质量]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、单元与阵列结构], [*1T1C 与多级并行*],
      [破坏性电荷共享读出 \ 灵敏放大器兼行缓冲 \ 多级阵列与地址映射]),
    (1 * (bw + gap), [二、命令时序与标准], [*状态机与代际演进*],
      [激活读写与预充电态 \ 命中与冲突延迟核算 \ DDR5 与 HBM3 取舍]),
    (2 * (bw + gap), [三、控制器与抗干扰], [*乱序调度与服务质量*],
      [读写队列与写排空水线 \ 行命中优先重排调度 \ 多核干扰与公平配额]),
    (3 * (bw + gap), [四、刷新缩放与能效], [*保持特征与智能控能*],
      [温度漏电与刷新损耗 \ 分级刷新与子阵列并行 \ 掉电自刷新与智能调频]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([时序\ 协议], [乱序\ 管控], [物理\ 演进])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[衔接上下游存储体系])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*向上承接处理器缓存与虚拟内存，向下延伸至新型存储与硬件安全*\
      #small[承接第 3.3 节末级缓存缺失请求流，并为第 3.4.3 节存内计算以及第 9.1.7 节内存读干扰防护奠定物理基础]],
    new: false, w: 0.85pt)
})
