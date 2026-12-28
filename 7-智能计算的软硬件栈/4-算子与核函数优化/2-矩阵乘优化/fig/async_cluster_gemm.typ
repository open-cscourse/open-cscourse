// 7.4.2 现代图形处理器集群级异步搬运与线程束角色分化矩阵乘流水架构图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 总宽 14.20 cm
  // 左侧 片外显存与二级缓存 + TMA 多播引擎 (0.0 .. 3.70)
  unit(draw, (0.0, 0.20), (2.25, 5.60),
    align(center)[*片外显存与*\ *二级缓存*\ #v(6pt)
      #tiny[$A$ 矩阵分块 \ #v(4pt) $B$ 矩阵分块 \ #v(4pt) 张量映射描述符 \ 自动处理越界补零 \ 与异或物理换址]],
    bg: grey, c: ink, w: 0.85pt)

  // 簇外框 (线程块簇 2 个协同 SM 示意，上为主展开 SM0，下为簇内协同 SM1 接收多播)
  rect((2.55, 0.05), (13.90, 5.75), radius: 0.14, fill: accent.lighten(96%), stroke: 0.9pt + accent)
  content((8.225, 5.48), anchor: "center", text(fill: accent)[*同一线程块簇（Thread Block Cluster）内的异步多播与角色分化流水*])

  // SM 0 详细结构 (y: 1.55 .. 5.20)
  rect((2.78, 1.55), (13.68, 5.20), radius: 0.10, fill: white, stroke: 0.8pt + ink)
  content((8.23, 4.96), anchor: "center", small[*流式多处理器 SM 0 内部角色分化（Warp Specialization）*])

  // TMA 硬件单元
  unit(draw, (3.00, 3.45), (5.20, 4.68),
    align(center)[#small(text(fill: accent)[*TMA 搬运引擎*])\
      #tiny[不占算术指令槽 \ 绕过寄存器直写]],
    new: true, w: 0.8pt)

  // 生产者线程束组
  unit(draw, (3.00, 1.80), (5.20, 3.15),
    align(center)[#small(text(fill: gold)[*生产者线程束*])\
      #tiny[释放多余寄存器 \ 等空屏障发 TMA]],
    bg: gold.lighten(92%), c: gold, w: 0.8pt)

  // 双向交互箭头
  line((2.25, 4.06), (3.00, 4.06), stroke: 0.9pt + accent, mark: arrow(accent))
  line((4.10, 3.15), (4.10, 3.45), stroke: 0.8pt + gold, mark: arrow(gold))

  // 共享内存多级环形缓冲区
  unit(draw, (5.65, 1.80), (8.45, 4.68),
    align(center)[#small(text(fill: accent)[*共享内存环形队列*])\
      #v(3pt)
      #tiny[槽位 $0$ 至槽位 $S-1$ \ 存放异或换址分块 \ 配套满屏障（计字节） \ 与空屏障（计到达）]],
    new: true, w: 0.85pt)

  line((5.20, 4.06), (5.65, 4.06), stroke: 0.9pt + accent, mark: arrow(accent))
  line((5.65, 2.45), (5.20, 2.45), stroke: 0.8pt + gold, mark: arrow(gold))

  // 消费者计算线程束组 0 & 1 (乒乓交替)
  unit(draw, (8.90, 3.32), (11.55, 4.68),
    align(center)[#small(text(fill: okc)[*消费者线程束组 0*])\
      #tiny[扩充累加寄存器配额 \ 等满屏障发矩阵指令]],
    bg: okc.lighten(92%), c: okc, w: 0.8pt)

  unit(draw, (8.90, 1.80), (11.55, 3.15),
    align(center)[#small(text(fill: okc)[*消费者线程束组 1*])\
      #tiny[乒乓交替占用张量核 \ 隐藏尾声写回延迟]],
    bg: okc.lighten(92%), c: okc, w: 0.8pt)

  line((8.45, 4.00), (8.90, 4.00), stroke: 0.85pt + okc, mark: arrow(okc))
  line((8.45, 2.65), (8.90, 2.65), stroke: 0.85pt + okc, mark: arrow(okc))

  // 尾声融合与代理栅栏写回
  unit(draw, (11.90, 1.80), (13.50, 4.68),
    align(center)[#small[*尾声融合*]\
      #v(3pt)
      #tiny[偏置激活融合 \ 命名屏障同步 \ 代理栅栏刷出 \ TMA 块写回]],
    bg: grey, c: ink, w: 0.8pt)

  line((11.55, 4.00), (11.90, 4.00), stroke: 0.8pt + ink, mark: arrow(ink))
  line((11.55, 2.48), (11.90, 2.48), stroke: 0.8pt + ink, mark: arrow(ink))

  // 簇内多播到相邻 SM 1
  unit(draw, (2.78, 0.25), (13.68, 1.28),
    align(center)[#small(text(fill: accent)[*簇内协同流式多处理器 SM 1（分布式共享内存硬件多播）*])\
      #tiny[单次读取将共享分块同时多播写入 SM 0 与 SM 1 环形槽位，使簇内二级缓存带宽需求减半]],
    bg: white, c: accent, w: 0.8pt)

  line((4.10, 3.45), (2.90, 3.45), (2.90, 0.76), stroke: (paint: accent, thickness: 0.85pt, dash: "dashed"), mark: arrow(accent))
})
