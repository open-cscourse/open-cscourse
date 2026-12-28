// 3.5.3 总线与系统互连开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.57
  let W = 4 * bw + 3 * gap  // 14.19 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*总线与系统互连的核心矛盾与演进主线*\
      #small[多主核心与高速外设如何在导线偏斜、存储延迟与共享争用约束下实现高并发无死锁互连]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、总线仲裁与分离事务], [*共享总线与仲裁*],
      [地址数据复用与分离 \ 优先级与赤字轮询 \ 请求与响应解耦流水]),
    (1 * (bw + gap), [二、双向握手与 AXI4], [*防死锁握手与五通道*],
      [双向有效就绪反压律 \ 双槽切片断组合路径 \ 五通道突发与乱序标识]),
    (2 * (bw + gap), [三、交叉开关与片上 QoS], [*并发矩阵与服务质量*],
      [全连接开关与体冲突 \ 高低速分层桥接矩阵 \ 令牌桶限流保实时流]),
    (3 * (bw + gap), [四、PCIe 与芯片间互连], [*高速串行与一致互连*],
      [串行嵌时钟消除偏斜 \ 三层包协议与信用流控 \ 一致性与多卡直连网]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([协议\ 硬化], [空间\ 扩展], [跨芯片\ 延伸])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[引出大规模多跳网络])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*向上承接外设编址与直接内存访问主控，向下引出片上网络与分布式加速器互连*\
      #small[承接第 3.5.1 节寄存器映射与第 3.5.2 节多主突发，并为第 3.5.4 节片上网络及第 8 章集群通信奠基]],
    new: false, w: 0.85pt)
})
