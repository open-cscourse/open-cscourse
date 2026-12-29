#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 1.85), (17.6, 5.15), radius: 0.14, fill: soft, stroke: 0.7pt + grey)
  content((8.8, 4.82), [无服务器 FaaS 冷启动耗时拆解与快照保活加速])

  rect((0.6, 3.92), (3.5, 4.46), fill: grey, stroke: 0.65pt + ink)
  content((2.05, 4.19), [#tiny[调度建沙箱]])
  rect((3.5, 3.92), (7.4, 4.46), fill: bad.lighten(86%), stroke: 0.65pt + bad)
  content((5.45, 4.19), [#tiny[拉取镜像与代码层]])
  rect((7.4, 3.92), (13.4, 4.46), fill: amb.lighten(86%), stroke: 0.65pt + amb)
  content((10.4, 4.19), [#tiny[语言运行时与依赖导入]])
  content((15.45, 4.19), [#small[完整冷启 350 ms]])

  rect((0.6, 3.04), (5.4, 3.58), fill: accent.lighten(85%), stroke: 0.75pt + accent)
  content((3.0, 3.31), [#tiny[微虚拟机快照按需缺页恢复]])
  content((9.6, 3.31), [#small[快照冷启 28 ms（重置随机种子）]])

  rect((0.6, 2.16), (2.5, 2.7), fill: okc.lighten(85%), stroke: 0.75pt + okc)
  content((1.55, 2.43), [#tiny[热复用]])
  content((8.2, 2.43), [#small[保活热池 2 ms（静默超时缩容至零）]])

  boxnode(draw, (0.0, 0.0), (8.0, 1.42),
    [事件驱动短命 FaaS 函数池\ #tiny[毫秒级按量计费，无本地持久状态]],
    new: true)

  boxnode(draw, (9.6, 0.0), (17.6, 1.42),
    [外部 BaaS 托管状态底座\ #tiny[连接代理 + 临时缓存 + S3 / 键值库]],
    bg: okc.lighten(90%), c: okc)

  line((8.0, 0.71), (9.6, 0.71), stroke: 0.95pt + okc, mark: arrow(okc))
})
