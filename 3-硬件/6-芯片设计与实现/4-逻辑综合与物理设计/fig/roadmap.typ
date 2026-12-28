// 3.6.4 逻辑综合与物理设计开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 6.02),
    align(center)[*功能冻结的可综合 RTL 跨越纳米互连与物理规则转化为版图的核心追问*\
      #small[如何在面积、功耗与千兆赫兹时序约束下，经三阶段综合映射与布局、时钟树、布线签核闭环实现收敛]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、可综合子集与综合], [*三阶段网表映射*],
      [可综合子集与 SDC 约束 \ GTECH 翻译与布尔化简 \ 标准单元库工艺映射]),
    (1 * (bw + gap), [二、微结构变换与 PPA], [*数据通路与重定时*],
      [加法器树帕累托权衡 \ 重定时与门控时钟插入 \ WNS/TNS 与线负载局限]),
    (2 * (bw + gap), [三、布图供电与布局], [*物理规划与线长优化*],
      [硬宏贴边与禁布保护圈 \ 正交电源网防压降电迁 \ 全局解析与详细布局]),
    (3 * (bw + gap), [四、时钟布线与签核], [*时序收敛与开源生态*],
      [平衡时钟树控偏斜抖动 \ 全局拥塞与详细布线 \ STA 缓冲收敛与开源栈]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([网表\ 移交], [坐标\ 落定], [物理\ 签核])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[导出 GDSII 交付物理终审])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*承接前端可综合 RTL 与验证冻结产物，输出时序与设计规则收敛的物理版图*\
      #small[衔接第 3.6.1 至 3.6.3 节工艺库与前端验证闭环，铺垫第 3.6.5 节流片成本核算与第 3.6.6 节低功耗 SoC]],
    new: false, w: 0.85pt)
})
