// MCUNet 架构搜索与编译期推理引擎联合协同闭环
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左：传统运行时解释器开销
  rect((0.0, 0.4), (5.5, 5.8), radius: 0.16, fill: grey_f, stroke: 0.85pt + grey_s)
  content((2.75, 5.32), [传统解释器部署])
  card(draw, (0.35, 3.35), (5.15, 4.75), small[全量算子编入 Flash\ 运行期动态解析图拓扑], bg: orange_f, c: orange_s)
  card(draw, (0.35, 1.75), (5.15, 3.05), small[描述符表占数十 KB\ 孤立缩减骨干损精度], bg: orange_f, c: orange_s)
  card(draw, (0.35, 0.68), (5.15, 1.48), small[算法与引擎割裂], bg: white, c: orange_s)

  // 右：MCUNet 联合协同闭环
  rect((6.2, 0.4), (17.5, 5.8), radius: 0.16, fill: grey_f, stroke: 0.85pt + blue_s)
  content((11.85, 5.32), [MCUNet 算法与引擎协同闭环])

  card(draw, (6.6, 2.55), (11.55, 4.75), [TinyNAS 架构搜索\ 按芯片硬顶定制空间\ 超网进化筛选子网], bg: blue_f, c: blue_s)
  card(draw, (12.25, 2.55), (17.1, 4.75), [TinyEngine 编译引擎\ 免解释器生裸机 C 码\ 静态装箱与原地卷积], bg: green_f, c: green_s)

  line((11.58, 3.92), (12.22, 3.92), stroke: 0.9pt + blue_s, mark: arrow(blue_s))
  line((12.22, 3.35), (11.58, 3.35), stroke: 0.9pt + green_s, mark: arrow(green_s))

  card(draw, (6.6, 0.65), (17.1, 2.05), [峰值激活内存削减约三分之二\ 省出的 SRAM 反哺更高分辨率与通道宽度], bg: green_f, c: green_s)
  line((9.08, 2.52), (9.08, 2.05), stroke: 0.85pt + green_s, mark: arrow(green_s))
  line((14.68, 2.52), (14.68, 2.05), stroke: 0.85pt + green_s, mark: arrow(green_s))
})
