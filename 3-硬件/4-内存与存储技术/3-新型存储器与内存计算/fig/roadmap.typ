// 3.4.3 新型存储器与内存计算开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 6.02),
    align(center)[*内存墙与介质鸿沟下的双重核心追问*\
      #small[如何利用字节级非易失介质与池化解聚突破单机容量瓶颈，并借存内与近存计算消除片外数据搬运墙]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、介质与混合分层], [*新型 NVM 与混合内存*],
      [相变磁阻与阻变机理 \ 读写不对称与写磨损 \ 硬件缓存与页热分层]),
    (1 * (bw + gap), [二、持久与池化解聚], [*崩溃一致与 CXL 池化*],
      [易失缓存乱序写陷阱 \ 显式刷回与栅栏日志 \ CXL 跨节点内存解聚]),
    (2 * (bw + gap), [三、存内原位批量算], [*DRAM 与模拟交叉阵*],
      [子阵列整行快速拷贝 \ 三行电荷多数表决门 \ 阻变阵列模拟乘累加]),
    (3 * (bw + gap), [四、近存架构与应用], [*近存核与卸载收益界*],
      [三维逻辑层与缓冲核 \ 地址转换与一致性域 \ 访存受限核提速边界]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([持久\ 编址], [搬运\ 破局], [数字\ 扩展])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[衔接软硬件与智能计算栈])

  unit(draw, (0, 0.08), (W, 1.15),
    align(center)[*向上衔接互连总线、三维封装与操作系统，向下支撑并行加速与大模型推理*\
      #small[承接第 3.4.1 节 DRAM 阵列与第 3.4.2 节闪存，联动第 3.5 节 CXL、第 3.6.6 节三维集成、第 5.2.3 节与第 8.2 节]],
    new: false, w: 0.85pt)
})
