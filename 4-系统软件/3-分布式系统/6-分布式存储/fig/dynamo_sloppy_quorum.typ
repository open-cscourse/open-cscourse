#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.0), (17.1, 6.2), radius: 0.14, fill: soft, stroke: 0.7pt + ink.lighten(50%))

  box_node(draw, (0.35, 2.25), (4.20, 4.50),
    [#small[对称协调客户端]\ #tiny[N=3, W=2, R=2]\ #tiny[要求永远可写]],
    bg: white, c: accent)

  box_node(draw, (0.35, 0.45), (4.20, 1.80),
    [#tiny[常态满足 R+W>N]\ #tiny[读写必有交集]],
    bg: white, c: ink.lighten(30%), w: 0.7pt)

  box_node(draw, (5.05, 4.15), (10.15, 5.25),
    [#small[原主节点 A（存活落盘，第 1 票）]],
    bg: accent.lighten(91%), c: accent)

  box_node(draw, (5.05, 2.75), (10.15, 3.85),
    [#small[原主节点 B（网络分区失联）]],
    bg: bad.lighten(93%), c: bad)

  box_node(draw, (5.05, 1.35), (10.15, 2.45),
    [#small[原主节点 C（网络分区失联）]],
    bg: bad.lighten(93%), c: bad)

  box_node(draw, (11.00, 3.15), (16.75, 5.25),
    [#small[顺延替补节点 D（第 2 票）]\ #tiny[凑满 W=2 即返回成功]\ #tiny[附带提示标签 hint -> B]],
    bg: okc.lighten(91%), c: okc)

  box_node(draw, (11.00, 0.45), (16.75, 2.45),
    [#small[最终一致收敛闭环]\ #tiny[向量时钟保留并发兄弟版本]\ #tiny[读修复加 Merkle 树反熵]],
    bg: amb.lighten(92%), c: amb)

  line((4.20, 4.00), (5.05, 4.70), stroke: 1.0pt + accent, mark: arrow(accent))
  line((4.20, 3.30), (5.05, 3.30), stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"), mark: arrow(bad))
  line((4.20, 2.65), (5.05, 1.90), stroke: (paint: bad, thickness: 0.85pt, dash: "dashed"), mark: arrow(bad))

  line((2.28, 4.50), (2.28, 5.72), (13.88, 5.72), (13.88, 5.25), stroke: 1.05pt + okc, mark: arrow(okc))

  line((11.00, 3.45), (10.15, 3.35), stroke: (paint: okc, thickness: 0.95pt, dash: "dashed"), mark: arrow(okc))
  content((7.60, 0.78), [#tiny[故障恢复后由替补节点 D 向原主 B 异步回传提示副本]])
})
