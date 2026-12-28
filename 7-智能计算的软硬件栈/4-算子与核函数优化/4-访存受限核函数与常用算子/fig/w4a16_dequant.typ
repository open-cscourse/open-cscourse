// 逐点表达式融合代码生成模板与 W4A16 字节位打包及寄存器无分支即时反量化流水。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左半栏：逐点有向无环图自动融合代码生成
  unit(draw, (0, 0.10), (5.85, 5.65), [], bg: accent.lighten(94%), c: accent, w: 0.8pt)
  content((2.92, 5.34), anchor: "center", small(text(fill: accent)[*逐点子图自动代码生成模板*]))

  unit(draw, (0.35, 4.18), (5.50, 5.02),
    tiny[任意逐点算术与激活有向无环子图 \ （如乘缩放、加偏置、激活、类型转换）], bg: white, c: accent)
  line((2.92, 4.18), (2.92, 3.75), stroke: 0.75pt + accent, mark: arrow(accent))

  unit(draw, (0.35, 2.45), (5.50, 3.72),
    tiny[*编译器表达式内联与骨架拼接* \
      外层复用统一向量化网格跨步骨架 \
      内层将全部节点折叠为纯寄存器表达式], new: true)
  line((2.92, 2.45), (2.92, 2.02), stroke: 0.75pt + accent, mark: arrow(accent))

  unit(draw, (0.35, 0.38), (5.50, 2.00),
    tiny[*工程收益* \
      消除组合爆炸的手写维护负担 \
      所有中间节点零片外显存落地], bg: okc.lighten(88%), c: okc)

  // 右半栏：W4A16 子字节位打包与寄存器无分支魔数即时反量化
  unit(draw, (6.20, 0.10), (W, 5.65), [], bg: okc.lighten(95%), c: okc, w: 0.85pt)
  content((10.10, 5.34), anchor: "center", small(text(fill: okc)[*W4A16 子字节打包与寄存器无分支即时反量化*]))

  unit(draw, (6.55, 4.18), (13.85, 5.02),
    tiny[片外 HBM 存放紧凑 `uint4` 打包权重 \ 单字节含高低两个 $4$ 比特权重，流量减至四分之一],
    bg: white, c: okc)
  line((10.20, 4.18), (10.20, 3.75), stroke: 0.8pt + okc, mark: arrow(okc))

  unit(draw, (6.55, 2.45), (13.85, 3.72),
    tiny[*寄存器无分支位掩码解包与半精度魔数转换* \
      移位掩码取 $q_0, q_1$，按位或拼入半精度指数魔数 `0x6400` \
      直接得浮点 $1024 + q$，减偏置常量绕开慢速整转浮单元],
    bg: okc.lighten(86%), c: okc, w: 0.85pt)
  line((10.20, 2.45), (10.20, 2.02), stroke: 0.8pt + okc, mark: arrow(okc))

  unit(draw, (6.55, 0.38), (13.85, 2.00),
    tiny[*乘分组缩放因子并送入矩阵乘或向量内积累加器* \
      反量化后的半精度权重仅驻寄存器，绝不写回片外显存 \
      同时突破解码期片外带宽瓶颈与片上类型转换吞吐瓶颈],
    new: true)
})
