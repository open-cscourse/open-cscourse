#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.0), (17.8, 7.2), radius: 0.16, fill: soft, stroke: 0.7pt + grey)

  // 顶部阶段标签框
  card(draw, (2.6, 6.20), (4.4, 6.92), [#small[客户端请求]], bg: white, c: ink.lighten(30%))
  card(draw, (4.7, 6.20), (7.6, 6.92), [#small[1. 预准备 $O(N)$]], bg: accent.lighten(90%), c: accent)
  card(draw, (7.9, 6.20), (11.3, 6.92), [#small[2. 准备 $O(N^2)$]], bg: okc.lighten(90%), c: okc)
  card(draw, (11.6, 6.20), (15.0, 6.92), [#small[3. 提交 $O(N^2)$]], bg: purp.lighten(91%), c: purp)
  card(draw, (15.3, 6.20), (17.4, 6.92), [#small[执行回包]], bg: white, c: ink.lighten(30%))

  // 左侧角色卡片
  card(draw, (0.3, 5.15), (2.3, 5.85), [#small[客户端 $C$]], bg: white, c: ink)
  card(draw, (0.3, 4.10), (2.3, 4.80), [#small[主节点 $R_0$]], bg: accent.lighten(90%), c: accent)
  card(draw, (0.3, 3.05), (2.3, 3.75), [#small[备份 $R_1$]], bg: white, c: ink)
  card(draw, (0.3, 2.00), (2.3, 2.70), [#small[备份 $R_2$]], bg: white, c: ink)
  card(draw, (0.3, 0.95), (2.3, 1.65), [#small[恶意 $R_3$]], bg: bad.lighten(90%), c: bad)

  // 生命线
  line((2.5, 5.50), (17.4, 5.50), stroke: 0.6pt + ink.lighten(45%))
  line((2.5, 4.45), (17.4, 4.45), stroke: 0.6pt + ink.lighten(45%))
  line((2.5, 3.40), (17.4, 3.40), stroke: 0.6pt + ink.lighten(45%))
  line((2.5, 2.35), (17.4, 2.35), stroke: 0.6pt + ink.lighten(45%))
  line((2.5, 1.30), (17.4, 1.30), stroke: (paint: bad.lighten(25%), thickness: 0.6pt, dash: "dashed"))

  // 请求
  line((2.9, 5.50), (4.2, 4.45), stroke: 0.85pt + ink, mark: arrow(ink))

  // 预准备扇出
  line((4.9, 4.45), (7.3, 3.40), stroke: 0.85pt + accent, mark: arrow(accent))
  line((4.9, 4.45), (7.3, 2.35), stroke: 0.85pt + accent, mark: arrow(accent))
  line((4.9, 4.45), (7.3, 1.30), stroke: 0.85pt + accent, mark: arrow(accent))

  // 准备全对全广播
  line((8.1, 3.40), (11.0, 4.45), stroke: 0.75pt + okc, mark: arrow(okc))
  line((8.1, 3.40), (11.0, 2.35), stroke: 0.75pt + okc, mark: arrow(okc))
  line((8.1, 2.35), (11.0, 4.45), stroke: 0.75pt + okc, mark: arrow(okc))
  line((8.1, 2.35), (11.0, 3.40), stroke: 0.75pt + okc, mark: arrow(okc))
  line((8.1, 1.30), (11.0, 2.35), stroke: (paint: bad, thickness: 0.7pt, dash: "dashed"), mark: arrow(bad))

  // 提交全对全广播
  line((11.8, 4.45), (14.7, 3.40), stroke: 0.75pt + purp, mark: arrow(purp))
  line((11.8, 4.45), (14.7, 2.35), stroke: 0.75pt + purp, mark: arrow(purp))
  line((11.8, 3.40), (14.7, 4.45), stroke: 0.75pt + purp, mark: arrow(purp))
  line((11.8, 3.40), (14.7, 2.35), stroke: 0.75pt + purp, mark: arrow(purp))
  line((11.8, 2.35), (14.7, 4.45), stroke: 0.75pt + purp, mark: arrow(purp))
  line((11.8, 2.35), (14.7, 3.40), stroke: 0.75pt + purp, mark: arrow(purp))

  // 回包集齐 f+1 票
  line((15.5, 4.45), (17.1, 5.50), stroke: 0.8pt + ink, mark: arrow(ink))
  line((15.5, 3.40), (17.1, 5.50), stroke: 0.8pt + ink, mark: arrow(ink))
  line((15.5, 2.35), (17.1, 5.50), stroke: 0.8pt + ink, mark: arrow(ink))

  // 底部跨视图不变式横幅
  card(draw, (2.6, 0.16), (17.4, 0.80),
    [#tiny[准备集齐 $2f + 1$ 票定同视图唯一序；提交集齐 $2f + 1$ 票保至少 $f + 1$ 台诚实节点持证跨越视图切换]],
    bg: white, c: accent)
})
