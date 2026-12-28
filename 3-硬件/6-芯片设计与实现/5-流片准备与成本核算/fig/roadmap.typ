// 3.6.5 流片准备与成本核算开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 6.02),
    align(center)[*版图交付制版前的零违例终审与晶圆制造成本、面积及性能能效核算追问*\
      #small[如何保障硅片一次流片可制造可测试，并定量评估良率成本、面积构成与同口径诚实性能指标]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、物理签核与 DFT], [*零违例终审与可测性*],
      [DRC 天线效应与密度填充 \ LVS 版图比对与 LEC 核验 \ 扫描链 ATPG 与 MBIST]),
    (1 * (bw + gap), [二、晶圆良率与经济学], [*掩膜摊薄与良率定律*],
      [MPW 拼车对比专用掩膜 \ 300 mm 晶圆 DPW 估算 \ 负二项式良率与芯粒动机]),
    (2 * (bw + gap), [三、面积预算与边界], [*等效门数与存储占比*],
      [kGE 归一化与利用率余量 \ 6T SRAM 占核心过半面积 \ 焊盘受限对比核心受限]),
    (3 * (bw + gap), [四、性能能效与审计], [*同口径诚实评估规范*],
      [峰值与有效吞吐及能效 \ 稀疏裁剪与跨角拼接陷阱 \ 同工艺同面积单工作点]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([交付\ 制版], [硅片\ 预算], [系统\ 评估])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[建立多芯粒架构决策依据])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*承接布局布线收敛版图，贯通晶圆制造良率经济学与诚实 PPA 系统工程标尺*\
      #small[衔接第 3.6.4 节后端物理实现产物，直接导出第 3.6.6 节低功耗 SoC 与芯粒（Chiplet）解耦集成]],
    new: false, w: 0.85pt)
})
