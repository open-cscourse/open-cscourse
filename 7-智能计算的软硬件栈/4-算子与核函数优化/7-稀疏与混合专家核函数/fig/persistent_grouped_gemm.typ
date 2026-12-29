// 持久化分组矩阵乘的设备端虚拟分块偏移表与常驻线程块调度图
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 顶部 设备端虚拟分块偏移表
  card(
    draw,
    (0.4, 3.65),
    (16.8, 5.45),
    text(fill: blue_s)[设备端虚拟分块偏移表（驻留显存，零 CPU 主机同步等待）\ 活跃专家 `[E0, E1, E3]` 行分块数 `[4, 3, 3]`  `->`  `tile_offsets = [0, 4, 7, 10]`],
    bg: blue_f,
    c: blue_s,
  )

  content((8.6, 3.05), anchor: "center", small(text(fill: org_s)[二分查找 `tile_offsets` 解析所属活跃专家与局部行起点]))

  line((4.5, 3.65), (2.7, 2.45), stroke: 0.8pt + blue_s, mark: arr(blue_s))
  line((8.6, 3.65), (8.6, 2.45), stroke: 0.8pt + blue_s, mark: arr(blue_s))
  line((12.7, 3.65), (14.5, 2.45), stroke: 0.8pt + blue_s, mark: arr(blue_s))

  // 底部 三个常驻流式多处理器线程块
  card(
    draw,
    (0.0, 0.35),
    (5.4, 2.42),
    text(fill: grn_s)[常驻线程块 SM 0\ 跨步认领分块 `0, 3, 6, 9`\ 连续切换对应权重 `W_e`],
    bg: grn_f,
    c: grn_s,
  )
  card(
    draw,
    (5.9, 0.35),
    (11.3, 2.42),
    text(fill: grn_s)[常驻线程块 SM 1\ 跨步认领分块 `1, 4, 7`\ 连续切换对应权重 `W_e`],
    bg: grn_f,
    c: grn_s,
  )
  card(
    draw,
    (11.8, 0.35),
    (17.2, 2.42),
    text(fill: grn_s)[常驻线程块 SM 2\ 跨步认领分块 `2, 5, 8`\ 连续切换对应权重 `W_e`],
    bg: grn_f,
    c: grn_s,
  )
})
