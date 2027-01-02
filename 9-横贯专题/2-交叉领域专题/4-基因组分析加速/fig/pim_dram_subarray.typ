// 近内存（HBM 逻辑层）与 DRAM 子阵列原位种子初筛架构
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 7.1), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 6.65), anchor: "center", [近内存（HBM 逻辑层）与 DRAM 子阵列原位初筛])

  // 左半部：三维堆叠 HBM 逻辑层 GRIM-Filter
  rect((0.4, 0.45), (8.5, 6.1), radius: 0.12, fill: white, stroke: 0.8pt + blue)
  content((4.45, 5.72), anchor: "center", small(text(fill: blue)[HBM 底层逻辑裸片（GRIM-Filter）]))

  boxnode(draw, (0.8, 3.8), (8.1, 5.25),
    small(text(fill: blue)[多层 DRAM 存储体\ 常驻窗口 $q$-gram 位向量表]),
    bg: blue_bg, c: blue)

  line((2.5, 3.8), (2.5, 2.9), stroke: 0.85pt + orange, mark: arrow(orange))
  line((4.45, 3.8), (4.45, 2.9), stroke: 0.85pt + orange, mark: arrow(orange))
  line((6.4, 3.8), (6.4, 2.9), stroke: 0.85pt + orange, mark: arrow(orange))
  content((4.45, 3.35), anchor: "center", tiny(text(fill: orange)[硅通孔 TSV（数百 GiB/s 栈内带宽）]))

  boxnode(draw, (0.8, 0.8), (8.1, 2.9),
    small(text(fill: green)[逻辑裸片并行位累加器\ 原位汇总读段短串命中分\ 削减约 90% 外部主存搬运]),
    bg: green_bg, c: green)

  // 右半部：DRAM 子阵列位线原位按位运算
  rect((9.1, 0.45), (17.2, 6.1), radius: 0.12, fill: white, stroke: 0.8pt + purple)
  content((13.15, 5.72), anchor: "center", small(text(fill: purple)[DRAM 子阵列位线布尔运算（Ambit）]))

  boxnode(draw, (9.5, 3.8), (16.8, 5.25),
    small(text(fill: purple)[同步激活多条字线\ 位线电荷共享直接多数表决]),
    bg: purple_bg, c: purple)

  line((13.15, 3.8), (13.15, 2.9), stroke: 0.85pt + purple, mark: arrow(purple))
  content((15.0, 3.35), anchor: "center", tiny(text(fill: purple)[数万比特行宽并发]))

  boxnode(draw, (9.5, 0.8), (16.8, 2.9),
    small(text(fill: accent)[感应放大器内完成 XOR / AND\ 数据不出子阵列即可预过滤\ 受面积与散热刷新红线约束]),
    bg: blue_bg, c: accent)
})
