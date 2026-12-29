// 逐点表达式融合代码生成模板与 W4A16 字节位打包及寄存器无分支魔数即时反量化。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：逐点子图自动代码生成模板
  content((3.90, 7.45), anchor: "center", text(fill: blue_s)[逐点子图自动代码生成])
  box_node(draw, (0.25, 5.45), (7.55, 6.95),
    small[拓扑排序逐点算术与激活子图\ （缩放、偏置、门控与转型）], tone: "blue", bg: white)
  line((3.90, 5.45), (3.90, 4.75), stroke: 0.85pt + blue_s, mark: arrow(blue_s))
  box_node(draw, (0.25, 2.55), (7.55, 4.72),
    small[外层复用向量化跨步骨架\ 内层内联折叠为纯寄存器算式], tone: "blue")
  line((3.90, 2.55), (3.90, 1.85), stroke: 0.85pt + grn_s, mark: arrow(grn_s))
  box_node(draw, (0.25, 0.25), (7.55, 1.82),
    small[免除组合手写，中间节点零 HBM 落地], tone: "green")

  // 右栏：W4A16 字节解包与半精度魔数即时反量化
  content((13.05, 7.45), anchor: "center", text(fill: grn_s)[W4A16 字节解包与魔数反量化])
  box_node(draw, (8.55, 5.45), (17.55, 6.95),
    small[HBM 读紧凑打包字节\ 单字节装两枚 4 比特权重，流量降为 1/4], tone: "green", bg: white)
  line((13.05, 5.45), (13.05, 4.75), stroke: 0.85pt + grn_s, mark: arrow(grn_s))
  box_node(draw, (8.55, 2.55), (17.55, 4.72),
    small[移位掩码取 $q_0, q_1$，按位或 `0x6400` 得 $1024 + q$\ 半精度减偏置绕开慢速 `I2F` 单元], tone: "green")
  line((13.05, 2.55), (13.05, 1.85), stroke: 0.85pt + blue_s, mark: arrow(blue_s))
  box_node(draw, (8.55, 0.25), (17.55, 1.82),
    small[乘分组步长直入累加器，绝不写回 HBM], tone: "blue")
})
