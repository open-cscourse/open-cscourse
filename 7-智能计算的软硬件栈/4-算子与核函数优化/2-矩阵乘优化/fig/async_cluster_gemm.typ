// 图 6：集群级 TMA 硬件多播与生产者消费者角色分化乒乓流水。
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左侧显存与二级缓存
  card(draw, (0.0, 0.25), (3.15, 7.15),
    [*显存与 L2*\
     $A, B$ 分块\
     张量描述符\
     越界补零\
     硬件异或],
    bg: gray_f, stroke_c: gray_s)

  // 线程块簇外框
  rect((3.60, 0.0), (17.55, 7.40), radius: 0.18, fill: gray_f, stroke: 0.9pt + blue_s)
  content((10.58, 6.95), anchor: "center", text(weight: "bold", fill: blue_s)[线程块簇多播与角色分化流水])

  // SM 0 主框
  rect((3.90, 1.95), (17.25, 6.45), radius: 0.14, fill: white, stroke: 0.8pt + gray_s)
  content((10.58, 6.08), anchor: "center", small[*SM 0 线程束角色分化*])

  card(draw, (4.15, 4.10), (7.05, 5.65),
    [*TMA 引擎*\
     #small[绕过寄存器直写]],
    bg: blue_f, stroke_c: blue_s)

  card(draw, (4.15, 2.20), (7.05, 3.75),
    [*生产者组*\
     #small[缩减寄存器配额]],
    bg: orange_f, stroke_c: orange_s)

  line((3.15, 4.88), (4.15, 4.88), stroke: 0.95pt + blue_s, mark: arrow(blue_s))
  line((5.60, 3.75), (5.60, 4.10), stroke: 0.85pt + orange_s, mark: arrow(orange_s))

  card(draw, (7.60, 2.20), (10.75, 5.65),
    [*共享内存*\ *环形队列*\
     槽 $0$ 至 $S - 1$\
     满空双屏障],
    bg: blue_f, stroke_c: blue_s)

  line((7.05, 4.88), (7.60, 4.88), stroke: 0.95pt + blue_s, mark: arrow(blue_s))
  line((7.60, 2.98), (7.05, 2.98), stroke: 0.85pt + orange_s, mark: arrow(orange_s))

  card(draw, (11.30, 4.10), (14.45, 5.65),
    [*消费者组 $0$*\
     #small[扩充累加寄存器]],
    bg: green_f, stroke_c: green_s)

  card(draw, (11.30, 2.20), (14.45, 3.75),
    [*消费者组 $1$*\
     #small[乒乓交替占核]],
    bg: green_f, stroke_c: green_s)

  line((10.75, 4.88), (11.30, 4.88), stroke: 0.9pt + green_s, mark: arrow(green_s))
  line((10.75, 2.98), (11.30, 2.98), stroke: 0.9pt + green_s, mark: arrow(green_s))

  card(draw, (14.95, 2.20), (17.00, 5.65),
    [*尾声写回*\
     融合激活\
     命名屏障\
     代理栅栏],
    bg: orange_f, stroke_c: orange_s)

  line((14.45, 4.88), (14.95, 4.88), stroke: 0.85pt + orange_s, mark: arrow(orange_s))
  line((14.45, 2.98), (14.95, 2.98), stroke: 0.85pt + orange_s, mark: arrow(orange_s))

  // SM 1 簇内协同接收多播
  card(draw, (3.90, 0.30), (17.25, 1.55),
    [*簇内协同 SM 1（分布式共享内存多播）*\
     单次 L2 读取广播写入 SM 0 与 SM 1 槽位，带宽减半],
    bg: blue_f, stroke_c: blue_s)

  line((3.40, 4.88), (3.40, 0.92), (3.90, 0.92),
    stroke: (paint: blue_s, thickness: 0.9pt, dash: "dashed"), mark: arrow(blue_s))
})
