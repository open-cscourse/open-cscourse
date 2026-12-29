// 4.3.7 整体同步并行 BSP 图计算（Pregel）超步消息传递与同步屏障图。
#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左区：超步 S 顶点并行计算
  rect((0.0, 1.45), (5.5, 6.30), radius: 0.14, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((2.75, 5.90), [#small[超步 S：顶点并行计算]])

  unit(draw, (0.4, 4.40), (5.1, 5.45), [#tiny[活跃 `v0`：聚合入信更新]], bg: white, c: accent)
  unit(draw, (0.4, 3.10), (5.1, 4.15), [#tiny[活跃 `v1`：沿出边发消息]], bg: white, c: accent)
  unit(draw, (0.4, 1.80), (5.1, 2.85), [#tiny[休眠 `v2`：投票保持停机]], bg: soft)

  // 中区：异步消息合并与全局同步屏障
  unit(draw, (6.2, 4.10), (11.0, 5.65),
    [#tiny[出边消息本地预合并\ 批量跨网异步投递]], new: true)

  unit(draw, (6.2, 1.80), (11.0, 3.55),
    [#tiny[全局同步屏障 Barrier\ 等待全节点计算与投递收齐]], bg: amber.lighten(90%), c: amber)

  line((5.1, 4.92), (6.2, 4.92), stroke: 0.85pt + accent, mark: arrow(accent))
  line((5.1, 3.62), (6.2, 4.65), stroke: 0.85pt + accent, mark: arrow(accent))
  line((8.6, 4.10), (8.6, 3.55), stroke: 0.85pt + amber, mark: arrow(amber))

  // 右区：超步 S+1 状态演进
  rect((11.7, 1.45), (18.0, 6.30), radius: 0.14, fill: okc.lighten(94%), stroke: 0.8pt + okc)
  content((14.85, 5.90), [#small[超步 S+1：唤醒或停机]])

  unit(draw, (12.1, 3.95), (17.6, 5.45),
    [#tiny[收信休眠顶点被重新唤醒\ 投票停机顶点转入休眠]], bg: white, c: okc)
  unit(draw, (12.1, 1.80), (17.6, 3.35),
    [#tiny[全图均休眠且零在途消息\ 全局不动点收敛终止]], bg: okc.lighten(88%), c: okc)

  line((11.0, 2.68), (12.1, 4.55), stroke: 0.85pt + okc, mark: arrow(okc))
  line((11.0, 2.50), (12.1, 2.50), stroke: 0.85pt + okc, mark: arrow(okc))

  // 底部权衡条
  unit(draw, (0.0, 0.0), (18.0, 1.10),
    [#tiny[省去逐轮边表混洗连接；超步速率受最慢节点与高度数顶点制约]],
    bg: soft, c: ink.lighten(30%))
})
