// 第 0 步：本机在两条轴上各走到哪里，以及吞吐型机器往哪个方向加。
// 左边两个数取自 5.1.1 与 5.1.6 在同一台机器上的实测，右边是本小节模型机的参数。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  // 本机：4 个逻辑处理器、2 个物理核、8 条单精度车道
  content((2.0, 4.0), anchor: "south", small[本机（5.1.1 与 5.1.6 实测）])
  for c in range(2) {
    unit(draw, (c * 1.9, 2.5), (c * 1.9 + 1.7, 3.8), [])
    content((c * 1.9 + 0.85, 3.6), tiny[物理核 #c])
    for t in range(2) {
      unit(draw, (c * 1.9 + 0.1 + t * 0.8, 2.9), (c * 1.9 + 0.8 + t * 0.8, 3.4), [],
        bg: grey.darken(6%))
      content((c * 1.9 + 0.45 + t * 0.8, 3.15), tiny[现场])
    }
    for l in range(8) {
      rect((c * 1.9 + 0.1 + l * 0.19, 2.6), (c * 1.9 + 0.1 + l * 0.19 + 0.16, 2.8),
        stroke: 0.4pt + accent.darken(10%), fill: accent.lighten(80%))
    }
  }
  content((1.85, 2.35), anchor: "north", tiny[一条指令 8 条单精度车道])
  content((1.85, 1.95), anchor: "north", small[
    同时在飞的工作最多 4 × 8 = 32 份，\
    而实测并行上限只有 2 倍左右])
  // 箭头
  line((4.0, 2.6), (5.1, 2.6), stroke: 1.2pt + accent, mark: arrow(accent))
  content((4.55, 2.72), anchor: "south", tiny(text(fill: accent)[加宽，加多]))
  // 吞吐型机器：一条指令流带 32 条通道，许多条指令流轮流发射
  content((8.6, 4.0), anchor: "south", small[本小节的模型机])
  unit(draw, (5.4, 3.3), (7.0, 3.8), [取指与译码], new: true)
  for l in range(16) {
    rect((5.4 + l * 0.38, 2.6), (5.4 + l * 0.38 + 0.34, 3.0),
      stroke: 0.5pt + accent.darken(10%), fill: accent.lighten(80%))
  }
  content((11.55, 2.8), anchor: "west", tiny[… 共 32 条通道])
  for l in range(16) {
    line((5.4 + l * 0.38 + 0.17, 3.3), (5.4 + l * 0.38 + 0.17, 3.0), stroke: 0.35pt + accent)
  }
  for s in range(3) {
    unit(draw, (5.4 + s * 1.3, 1.6), (5.4 + s * 1.3 + 1.2, 2.1), [], new: true)
    content((6.0 + s * 1.3, 1.85), tiny[线程束 #s])
  }
  content((9.4, 1.85), anchor: "west", tiny[… 共 16 到 64 个槽位])
  line((7.0, 3.55), (7.6, 3.55), stroke: 0.8pt + accent, mark: arrow(accent))
  content((7.7, 3.55), anchor: "west", tiny[每拍挑一个就绪的线程束发射一条指令])
  content((5.4, 1.35), anchor: "north-west", small[
    吞吐型机器在三件事上与左边不同：一条指令管 32 条通道而不是 8 条；\
    几十条执行流同时驻留而不是 4 条；谁在等数据就换一条发射，而不是把它加快。])
})
