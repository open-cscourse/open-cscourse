// 3.4.2 磁盘与闪存存储开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*持久外存系统的核心命题*\
      #small[如何在毫秒级机械寻道或非原地块擦除的物理约束下交付大容量、高吞吐、低延迟且持久可靠的存储底座]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、磁记录与冷归档], [*机械盘延迟与磁道调度*],
      [温彻斯特盘片磁道柱面 \ 寻道旋转传输三段延迟 \ 电梯调度与磁带光归档]),
    (1 * (bw + gap), [二、阵列与存储网络], [*冗余容错与远程块存储*],
      [条带镜像与分布式校验 \ 小写读改写四次盘惩罚 \ 纠删码与远程闪存网络]),
    (2 * (bw + gap), [三、闪存与固态架构], [*电荷隧穿与多级高并发*],
      [浮栅电荷陷阱隧穿擦写 \ 多电平电压窗与页块差 \ 通道裸片平面三级并行]),
    (3 * (bw + gap), [四、转换层与可靠性], [*异地映射与纠错新前沿*],
      [页级映射垃圾回收写放 \ 预留空间与删除通知协同 \ 分区接口与软判决纠错]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([多盘\ 聚合], [介质\ 革新], [固件\ 解耦])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[支撑全栈持久数据流])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*承接主存层次并支撑上层系统软件与智算存储*\
      #small[向下衔接第 3.5 节高速外设总线，向上支撑第 4.1 节文件系统、第 4.3.6 节分布式存储与第 8 章检查点持久化]],
    new: false, w: 0.85pt)
})
