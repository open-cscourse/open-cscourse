// 9.2.1 研究方法与技术的社会影响开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.20
  let gap = 0.65
  let W = 3 * bw + 2 * gap  // 13.90 cm

  unit(draw, (0, 5.30), (W, 6.40),
    align(center)[*问题起点（贯通 1.1.1 系统抽象层次栈与 5.2 定量剖析及优化规律）*\
      #small[跨越从问题算法到微结构器件的完整层次栈，确立定量设计标尺、实证科学规范与机房外的社会治理视野]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.30), (bw / 2, 4.64), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、跨层探索与代价闭合], [*体系结构设计方法*],
      [工作负载驱动与瓶颈定量定位 \ 跨层协同突破单层阿姆达尔上限 \ 功能与踪迹及周期级模拟器谱系 \ SimPoint 采样与多维代价核算]),
    (1 * (bw + gap), [二、实证归因与同行核验], [*科研方法与论文评审*],
      [从真实瓶颈凝练可证伪科学假设 \ 同等调优基线剔除稻草人虚高值 \ 正交因子消融与失效边界扫描 \ 建设性评审五关与可复现制品]),
    (2 * (bw + gap), [三、生态碳账与公平治理], [*人工智能、系统与社会*],
      [数据中心 PUE 与全周期碳足迹 \ 隐含制造碳与杰文斯效率反弹 \ 基础率差异下公平指标不可兼得 \ 开放权重双用途治理与伦理准则]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.38), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.84), (x + bw, 4.12),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([实证\ 检验], [外部\ 核算])
  for i in range(2) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 2.98), (x_to - 0.04, 2.98), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.48), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 2 * (bw + gap) + bw / 2
  line((x_last, 1.84), (x_last, 1.24), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.16, 1.54), anchor: "east", tiny[奠定 9.2 交叉专题方法论底座])

  unit(draw, (0, 0.08), (W, 1.20),
    align(center)[*9.2 交叉领域专题核心视角（衔接 9.2.2 量子底层重构与 9.2.3 至 9.2.4 基因组跨层加速）*\
      #small[一切有效系统创新均始于真实负载瓶颈测量，成于跨层协同与诚实实验归因，并终须对碳足迹与社会公平负责]],
    bg: safe.lighten(92%), c: safe, w: 0.85pt)
})
