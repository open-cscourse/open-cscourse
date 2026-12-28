// 4.3.2 时间与一致性模型开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 6.00),
    align(center)[*缺乏全局精确物理时钟下事件定序与多副本一致性的核心追问*\
      #small[如何在物理时钟偏斜与跨网延迟约束下刻画因果先后，并在实时新鲜度与弱连接高可用间划定严谨契约]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、逻辑时钟与组播], [*因果偏序与向量时钟*],
      [晶振漂移与偏斜倒置 \ 先行发生与标量时钟 \ 向量时钟与因果组播]),
    (1 * (bw + gap), [二、强一致性与 CAP], [*实时生效点与全序界*],
      [线性一致与实时区间 \ 顺序一致与程序顺序 \ 分区容忍与延迟权衡]),
    (2 * (bw + gap), [三、因果与会话保证], [*广域低延迟单调体验*],
      [因果一致与并发乱序 \ 读己所写与单调读取 \ 单调写入与写后跟随]),
    (3 * (bw + gap), [四、最终一致与 CRDT], [*并发分支与半格收敛*],
      [最后写入胜出丢更新 \ 向量分支与兄弟合并 \ 半格代数与集合收敛]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([全局\ 契约], [跨洲\ 放宽], [无锁\ 收敛])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[支撑共识协议与复制存储])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*承接多核存储序与远程调用容错，奠定分布式共识、事务与键值复制理论地基*\
      #small[呼应第 3.3 节硬件一致性与第 4.3.1 节 RPC，支撑第 4.3.3 至 4.3.6 节共识算法、分布式事务与 Dynamo 复制]],
    new: false, w: 0.85pt)
})
