// 3.5.2 直接内存访问开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*高吞吐输入输出数据搬运的核心矛盾与设计追问*\
      #small[如何让外设脱离处理器逐字干预、自主突发读写离散物理主存，同时守住缓存一致性、地址隔离与硬件流水效率]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、PIO 瓶颈与原理], [*总线主控四步握手*],
      [逐字往返锁死处理器 \ 门铃启动自主突发传 \ 周期窃取与单次中断]),
    (1 * (bw + gap), [二、离散页与双环队列], [*分散聚集与零锁环*],
      [虚拟连续对物理离散 \ 链式表式描述符聚合 \ 提交完成环与相位位]),
    (2 * (bw + gap), [三、一致性与地址保护], [*缓存同步与 IOMMU*],
      [绕过缓存双向旧数据 \ 软件刷回作废与窥探 \ IOVA 页表与越界拦截]),
    (3 * (bw + gap), [四、DMA 引擎微结构], [*双接口与二维分块*],
      [从口配参主口宽突发 \ 弹性缓冲与字节拼接 \ 多路仲裁与二维步长]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([虚拟页\ 碎片], [系统级\ 安全], [微结构\ 落地])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[衔接互连协议与上层系统])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*承接存储层次与中断机制，支撑高性能网络、加速器预取与硬件安全*\
      #small[衔接第 3.3 节缓存虚拟内存与第 3.5.3 节 AXI 总线，服务第 4.2.5 节内核旁路、第 7.4 节张量预取与第 9.1 节攻击防护]],
    new: false, w: 0.85pt)
})
