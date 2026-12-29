// 思维链扩展有效串行计算深度与自洽性多路采样投票
#import "common.typ": *
#show: page-setup

#canvas(length: 0.78cm, {
  import draw: *

  // 上侧对照：直接输出受限于单次 L 层深度
  card(draw, (0.0, 5.2), (4.2, 7.0), fill-c: slate-f, stroke-c: slate-s, [
    #title-txt(slate-s, [复杂多跳推理问题])\
    #sub[跨步算术与逻辑归因]
  ])
  line((4.2, 6.4), (5.5, 6.4), stroke: 0.85pt + orange-s, mark: arr(orange-s))
  card(draw, (5.5, 5.4), (11.5, 7.2), fill-c: orange-f, stroke-c: orange-s, [
    #title-txt(orange-s, [直接输出最终答案（深度 $L$）])\
    #sub[单拍前向电路深度不足易跳步算错]
  ])

  // 下侧主路径：思维链展开 m 步将串行深度扩展为 m*L
  line((2.1, 5.2), (2.1, 3.8), stroke: 0.85pt + blue-s, mark: arr(blue-s))
  card(draw, (0.0, 1.8), (4.4, 3.8), fill-c: blue-f, stroke-c: blue-s, [
    #title-txt(blue-s, [思维链显式展开])\
    #sub[生成 $z_1, z_2, dots, z_m$ 写回缓存]\
    #sub[有效串行深度扩至 $m dot L$]
  ])

  // 多路采样分支 (T > 0)
  line((4.4, 3.3), (5.6, 4.1), stroke: 0.85pt + blue-s, mark: arr(blue-s))
  line((4.4, 2.8), (5.6, 2.6), stroke: 0.85pt + blue-s, mark: arr(blue-s))
  line((4.4, 2.3), (5.6, 1.1), stroke: 0.85pt + orange-s, mark: arr(orange-s))

  card(draw, (5.5, 3.6), (11.6, 4.9), fill-c: white, stroke-c: blue-s, [
    #sub[采样链 1 拆吞吐项 $->$ 64 GiB]
  ])
  card(draw, (5.5, 2.0), (11.6, 3.3), fill-c: white, stroke-c: blue-s, [
    #sub[采样链 2 算单层键值 $->$ 64 GiB]
  ])
  card(draw, (5.5, 0.4), (11.6, 1.7), fill-c: orange-f, stroke-c: orange-s, [
    #sub[采样链 3 漏乘双字节 $->$ 32 GiB]
  ])

  // 自洽性投票与文法掩码输出
  line((11.6, 4.25), (12.6, 2.95), stroke: 0.85pt + green-s, mark: arr(green-s))
  line((11.6, 2.65), (12.6, 2.65), stroke: 0.85pt + green-s, mark: arr(green-s))
  line((11.6, 1.05), (12.6, 2.35), stroke: 0.85pt + orange-s, mark: arr(orange-s))

  card(draw, (12.6, 1.3), (17.7, 3.9), fill-c: green-f, stroke-c: green-s, [
    #title-txt(green-s, [自洽性多数表决])\
    #sub[边缘化潜层路径选 64 GiB]\
    #sub[配文法掩码保零语法错]
  ])
})
