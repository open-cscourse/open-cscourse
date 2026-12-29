// 3.5.4 无缓冲热土豆偏转路由与异构片上网络三级服务质量
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：无缓冲热土豆偏转路由
  rect((0, 0), (8.2, 6.1), radius: 0.14, fill: grey.lighten(65%), stroke: 0.7pt + ink.lighten(40%))
  content((4.1, 5.68), anchor: "center", small[无缓冲偏转与黄金包防活锁])

  boxnode(draw, (0.35, 3.85), (2.65, 4.95), tiny(text(fill: gold)[黄金包 P1\ 向东]), bg: gold.lighten(88%), c: gold)
  boxnode(draw, (0.35, 2.35), (2.65, 3.45), tiny[普通包 P2\ 向东], bg: accent.lighten(88%), c: accent)

  boxnode(draw, (3.15, 2.35), (5.25, 4.95),
    tiny[无缓冲路由\ 4 入 4 出\ 零输入队列],
    bg: white, c: accent)

  boxnode(draw, (5.75, 3.85), (7.85, 4.95), tiny(text(fill: okcol)[东口近路\ P1 获胜]), bg: okcol.lighten(88%), c: okcol)
  boxnode(draw, (5.75, 2.35), (7.85, 3.45), tiny(text(fill: bad)[北口偏转\ P2 绕行]), bg: bad.lighten(90%), c: bad)

  line((2.68, 4.40), (3.12, 4.40), stroke: 0.9pt + gold, mark: arrow(gold))
  line((2.68, 2.90), (3.12, 2.90), stroke: 0.9pt + accent, mark: arrow(accent))
  line((5.28, 4.40), (5.72, 4.40), stroke: 0.95pt + okcol, mark: arrow(okcol))
  line((5.28, 2.90), (5.72, 2.90), stroke: 0.95pt + bad, mark: arrow(bad))

  boxnode(draw, (0.35, 0.35), (7.85, 1.85),
    tiny[省缓冲面积与漏电\ 轮转黄金包保 $D$ 跳必达破活锁],
    bg: white, c: gold)

  // 右栏：异构多核 SoC 端到端三级 QoS
  rect((8.6, 0), (17.4, 6.1), radius: 0.14, fill: grey.lighten(65%), stroke: 0.7pt + ink.lighten(40%))
  content((13.0, 5.68), anchor: "center", small[异构片上网络三级服务质量])

  boxnode(draw, (8.95, 3.95), (11.55, 5.05), tiny(text(fill: okcol)[CPU 缺失读\ 延迟敏感]), bg: okcol.lighten(88%), c: okcol)
  boxnode(draw, (8.95, 2.45), (11.55, 3.55), tiny(text(fill: bad)[GPU 洪流\ 带宽密集]), bg: bad.lighten(90%), c: bad)

  boxnode(draw, (12.05, 3.95), (14.45, 5.05), tiny[高优直通], bg: white, c: okcol)
  boxnode(draw, (12.05, 2.45), (14.45, 3.55), tiny(text(fill: accent)[① 源端令牌桶\ 限流削峰]), bg: accent.lighten(88%), c: accent)

  line((11.58, 4.50), (12.02, 4.50), stroke: 0.9pt + okcol, mark: arrow(okcol))
  line((11.58, 3.00), (12.02, 3.00), stroke: 0.9pt + bad, mark: arrow(bad))

  boxnode(draw, (8.95, 0.35), (14.45, 1.95),
    tiny[② 高优虚通道快车道\ 时间分批仲裁防后台饿死],
    bg: white, c: accent)
  line((13.25, 3.92), (13.25, 1.98), stroke: 0.9pt + okcol, mark: arrow(okcol))
  line((13.95, 2.42), (13.95, 1.98), stroke: 0.9pt + accent, mark: arrow(accent))

  boxnode(draw, (14.95, 0.35), (17.05, 5.05),
    tiny[③ DRAM\ 控制器\ \ 继承\ AxQOS\ \ 优先服务\ CPU 读],
    bg: gold.lighten(90%), c: gold)
  line((14.48, 1.15), (14.92, 1.15), stroke: 1.0pt + gold, mark: arrow(gold))
})
