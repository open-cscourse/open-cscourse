// 1.1.1 计算机系统概观与设计原则开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*全书起点与核心追问*\
      #small[百亿晶体管与万卡集群如何组织为可理解、可编程、高性能且可演进的计算机与智能计算系统]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、起源与硬件演进], [*存储程序与算力变迁*],
      [图灵通用机与可计算性 \ 指令数据共用线性内存 \ 缩放终结与异构加速器]),
    (1 * (bw + gap), [二、抽象层次与思想], [*软硬件栈与核心定律*],
      [一叠互相解释的机器栈 \ 接口契约与抽象泄漏 \ 局部性与阿姆达尔定律]),
    (2 * (bw + gap), [三、复杂性与工程观], [*复杂性控制与端到端*],
      [状态爆炸与紧耦合传播 \ 模块化分层与硬件隔离 \ 端到端论点与演进设计]),
    (3 * (bw + gap), [四、原语与命名绑定], [*三大原语与间接寻址*],
      [解释器存储器通信链路 \ 名称空间与早晚绑定 \ 间接表与旁路快表协同]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([层次\ 封装], [约束\ 耦合], [原语\ 落地])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[投射为全书知识地图])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*统领全书三篇九章知识体系*\
      #small[第一篇计算机系统基础（第 1 至 4 章）、第二篇并行与智能计算（第 5 至 8 章）、第三篇横贯专题（第 9 章）]],
    new: false, w: 0.85pt)
})
