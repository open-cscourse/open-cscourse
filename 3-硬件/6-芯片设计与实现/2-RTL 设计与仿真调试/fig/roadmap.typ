// 3.6.2 RTL 设计与仿真调试开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*RTL 设计与仿真调试的核心矛盾与演进主线*\
      #small[如何以严谨可综合编码描述微结构与工艺宏，并借高速仿真与静态检查消除流片前隐患]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、可综合编码与部件], [*编码规范与通用部件*],
      [阻塞与非阻塞分离律 \ 三段状态机与复位器 \ 格雷码跨时钟域队列]),
    (1 * (bw + gap), [二、工艺封装与 IP 集成], [*标准宏包装与 IP 边界*],
      [无毛刺门控时钟单元 \ 编译型存储双模封装 \ 标准总线集成软硬核]),
    (2 * (bw + gap), [三、仿真原理与引擎], [*事件队列与编译加速*],
      [四值逻辑与分层队列 \ 事件驱动高精度追踪 \ 拓扑排序双值快编译]),
    (3 * (bw + gap), [四、协同接口与后仿真], [*跨界调测与门级签核*],
      [跨语言接口与虚拟板 \ 静态语法与跨域检查 \ 门级网表防乐观签核]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([物理\ 封装], [动态\ 求值], [闭环\ 签核])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[引出验证与综合流程])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*向上承接处理器互连微结构与工艺标准单元库，向下支撑功能验证与物理综合*\
      #small[承接第 3.1 至 3.5 节微结构与第 3.6.1 节单元库，并为第 3.6.3 节验证及第 3.6.4 节综合奠基]],
    new: false, w: 0.85pt)
})
