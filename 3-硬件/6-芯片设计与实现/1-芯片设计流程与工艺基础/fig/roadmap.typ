// 3.6.1 芯片设计流程与工艺基础开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 6.02),
    align(center)[*十亿晶体管数字芯片从架构规约走向纳米硅片的核心工程追问*\
      #small[如何在功耗墙与制造涨落约束下，依托标准单元契约与多工艺角签核实现功耗、性能与面积目标]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、设计流程与定律], [*前后端闭环与暗硅*],
      [前端验证到后端签核 \ 摩尔与登纳德缩放律 \ 漏电功耗墙与暗硅化]),
    (1 * (bw + gap), [二、工艺包与单元库], [*等高拼接与表征库*],
      [等高共轨标准单元行 \ NLDM 二维时序查找表 \ LEF 抽象与 GDS 版图]),
    (2 * (bw + gap), [三、驱动与多阈值选型], [*扇出驱动与漏电权衡*],
      [并联沟道驱动档位选 \ 同尺寸 HVT/SVT/LVT \ 关键路径零扰动替换]),
    (3 * (bw + gap), [四、工艺角与新器件], [*PVT 签核与立体栅*],
      [快慢工艺角与温反转 \ 建立与保持双端签核 \ FinFET 到 GAA 演进]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([代工\ 契约], [PPA\ 调优], [量产\ 落地])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[统领第 3.6 节全流程各环节])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*承接数字逻辑与处理器微结构，铺垫后续设计、验证、物理实现与芯粒集成*\
      #small[衔接第 3.1 至 3.5 节硬件逻辑，引出第 3.6.2 至 3.6.6 节 RTL 仿真、验证、综合布线、流片核算与低功耗 SoC]],
    new: false, w: 0.85pt)
})
