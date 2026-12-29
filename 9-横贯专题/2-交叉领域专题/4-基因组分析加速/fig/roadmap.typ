// 9.2.4 基因组分析加速开篇逻辑结构导图与全书跨层协同收官映射图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 4.20
  let gap = 0.65
  let W = 3 * bw + 2 * gap  // 13.90 cm

  unit(draw, (0, 5.45), (W, 6.58),
    align(center)[*问题起点（紧承 9.2.3 种子-过滤-扩展流水线，融贯全书位逻辑、加速器与存储体系）*\
      #small[突破百吉字节近似匹配的计算复杂度墙、总线数据搬运墙与传感器实时转换延迟墙，达成微秒至秒级闭环]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.45), (bw / 2, 4.78), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、位级算法与阵列微结构], [*序列比对加速*],
      [平移汉明掩码零假阴性预比对过滤 \ 短零游程消除与迷宫路由近似筛查 \ Myers 64 位列差分字长级并行 \ 反斜线波前脉动阵列与 GenASM]),
    (1 * (bw + gap), [二、近数据处理破除搬运墙], [*存储内基因组分析加速*],
      [纯算力提速受阿姆达尔定律封顶 \ 百吉字节废候选耗尽外部总线能量 \ HBM 逻辑层位向量近内存过滤 \ 固态盘闪存内原位拦截免除搬运]),
    (2 * (bw + gap), [三、跳过文本直连物理传感], [*原始信号基因组分析*],
      [纳米孔皮安级离子电流阶梯信号流 \ ReadUntil 反转电压实时弹出宿主 \ 碱基识别高延迟错失早期弹出窗口 \ 归一化量化信号哈希毫秒级闭环]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.52), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.90), (x + bw, 4.26),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([瓶颈\ 转移], [接口\ 消解])
  for i in range(2) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.04, 3.08), (x_to - 0.04, 3.08), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.58), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 2 * (bw + gap) + bw / 2
  line((x_last, 1.90), (x_last, 1.28), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.16, 1.59), anchor: "east", tiny[收束全书九章跨层知识闭环])

  unit(draw, (0, 0.08), (W, 1.24),
    align(center)[*全书跨层系统设计收官主旨（贯通第 1 至 2 章编码指令、第 3 至 6 章硬件系统与第 7 至 9 章智能交叉）*\
      #small[直面真实物理与数据瓶颈，敢于打破僵化层间黑盒接口，在位级编码、微结构阵列、存储层次与物理传感器间联动创新]],
    bg: safe.lighten(92%), c: safe, w: 0.85pt)
})
