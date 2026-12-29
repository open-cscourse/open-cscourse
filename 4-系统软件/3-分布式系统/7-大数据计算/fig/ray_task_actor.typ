// 4.3.7 Ray 无状态动态远程任务、对象谱系与有状态 GPU Actor 协同图。
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 上层数据与控制原语
  unit(draw, (0.0, 2.55), (5.0, 5.85),
    [#small[无状态远程任务]\ #tiny[CPU 动态异步派生]\ #tiny[纯函数解析与去重]],
    bg: white, c: accent)

  unit(draw, (6.1, 2.55), (11.7, 5.85),
    [#small[节点共享内存对象库]\ #tiny[返回不可变引用 `ObjectRef`]\ #tiny[驱逐丢失按对象谱系重算]],
    new: true)

  unit(draw, (12.8, 2.55), (18.0, 5.85),
    [#small[有状态 Actor 进程]\ #tiny[常驻独占 GPU 显存]\ #tiny[持可变权重串行调方法]],
    bg: okc.lighten(90%), c: okc)

  line((5.0, 4.40), (6.1, 4.40), stroke: 0.9pt + accent, mark: arrow(accent))
  line((11.7, 4.40), (12.8, 4.40), stroke: 0.9pt + okc, mark: arrow(okc))
  line((12.8, 3.30), (11.7, 3.30), stroke: (paint: okc, thickness: 0.8pt, dash: "dashed"), mark: arrow(okc))

  // 下层两级去中心化调度架构
  unit(draw, (0.0, 0.0), (8.7, 1.85),
    [#small[本地调度器 Raylet]\ #tiny[本机毫秒级优先派发，资源满载时向对等节点溢出]],
    bg: soft, c: accent)

  unit(draw, (9.3, 0.0), (18.0, 1.85),
    [#small[全局控制存储 GCS]\ #tiny[集中托管对象位置与节点元数据，消除中心调度瓶颈]],
    bg: soft, c: ink.lighten(25%))

  line((2.5, 2.55), (2.5, 1.85), stroke: (paint: accent, thickness: 0.75pt, dash: "dashed"), mark: arrow(accent))
  line((8.9, 2.55), (11.5, 1.85), stroke: (paint: ink, thickness: 0.75pt, dash: "dashed"), mark: arrow(ink))
})
