#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  rect((0.0, 0.0), (17.7, 6.7), radius: 0.16, fill: soft, stroke: 0.7pt + grey)

  // 顶层：二层链下高频执行层
  card(draw, (1.20, 4.95), (16.50, 6.25),
    [二层链下执行层（Layer-2 定序器）\ #tiny[链下批量处理数千笔交易，推进状态根 $R_"old" -> R_"new"$ 并压缩原始批次]],
    bg: accent.lighten(90%), c: accent)

  // 中间左：Optimistic Rollup
  card(draw, (0.55, 2.30), (8.50, 4.20),
    [乐观汇总（Optimistic Rollup）\ #tiny[默认采信 $R_"new"$，开启 7 天挑战期]\ #tiny[遇造假经二分查找提交单步欺诈证明回滚]],
    bg: amb.lighten(90%), c: amb)

  // 中间右：ZK-Rollup
  card(draw, (9.20, 2.30), (17.15, 4.20),
    [零知识汇总（ZK-Rollup）\ #tiny[链下生成简短零知识有效性证明]\ #tiny[一层合约常数级验算通过即刻获确定终局]],
    bg: purp.lighten(91%), c: purp)

  // 底层：一层主网共识与数据可用性
  card(draw, (0.55, 0.35), (17.15, 1.60),
    [一层主网共识与数据可用性底座（Layer-1）\ #tiny[永久托管压缩批次数据并裁决证明，单笔燃气成本摊薄数十倍]],
    bg: okc.lighten(90%), c: okc)

  line((5.20, 4.95), (4.52, 4.20), stroke: 0.9pt + amb, mark: arrow(amb))
  line((12.50, 4.95), (13.18, 4.20), stroke: 0.9pt + purp, mark: arrow(purp))
  line((4.52, 2.30), (4.52, 1.60), stroke: 0.9pt + okc, mark: arrow(okc))
  line((13.18, 2.30), (13.18, 1.60), stroke: 0.9pt + okc, mark: arrow(okc))
})
