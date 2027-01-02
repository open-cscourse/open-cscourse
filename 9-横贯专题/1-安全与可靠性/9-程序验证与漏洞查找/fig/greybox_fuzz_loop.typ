// 覆盖率引导灰盒模糊测试（AFL / libFuzzer）进化闭环与魔数突破效率对照
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  rect((0, 0), (17.6, 8.2), radius: 0.14, fill: slate_bg, stroke: 0.75pt + border)
  content((8.8, 7.75), anchor: "center", text(fill: ink)[覆盖率引导灰盒模糊测试（AFL / libFuzzer）边位图反馈进化闭环])

  // 顶部进化流水线
  boxnode(draw, (0.4, 4.7), (4.4, 7.0),
    small(text(fill: blue)[种子语料库\ Seed Corpus\ 能量调度优选前沿]),
    bg: blue_bg, c: blue)
  line((4.4, 5.85), (5.2, 5.85), stroke: 0.85pt + blue, mark: arrow(blue))

  boxnode(draw, (5.2, 4.7), (9.5, 7.0),
    small(text(fill: orange)[字节变异算子\ 位翻转 · 边界整数\ 删插 · 切片拼接]),
    bg: orange_bg, c: orange)
  line((9.5, 5.85), (10.3, 5.85), stroke: 0.85pt + orange, mark: arrow(orange))

  boxnode(draw, (10.3, 4.7), (17.2, 7.0),
    small(text(fill: green)[基本块边插桩目标程序\ `trace_bits[cur ^ prev]++`\ `prev = cur >> 1`（64 KiB 位图）]),
    bg: green_bg, c: green)

  // 下方分支裁决与反馈回路
  line((13.75, 4.7), (13.75, 3.3), stroke: 0.85pt + green, mark: arrow(green))

  boxnode(draw, (10.3, 0.55), (17.2, 3.3),
    small(text(fill: orange)[边覆盖率增量裁决\ 触发新边或新频次桶 -> 保留晋升\ 仅走旧路 -> 立即丢弃]),
    bg: white, c: orange)

  // 回注箭头至语料库
  line((10.3, 2.3), (8.9, 2.3), (8.9, 3.95), (2.4, 3.95), (2.4, 4.7), stroke: 0.85pt + green, mark: arrow(green))
  content((5.65, 4.22), anchor: "center", tiny(text(fill: green)[新边种子回注语料库，阶梯攀升深层分支]))

  // 左下效率定量对比框
  boxnode(draw, (0.4, 0.55), (8.3, 3.3),
    small(text(fill: ink)[32 位四字节魔数门卫期望步数对照\ 纯黑盒盲猜：$2^32 approx 4.29 times 10^9$ 次\ 拆字节灰盒：$4 times (4 times 2^8) = 4096$ 次]),
    bg: blue_bg, c: blue)
})
