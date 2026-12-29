#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 上层：80 字节哈希指针区块头链
  rect((0.0, 4.60), (17.8, 7.30), radius: 0.16, fill: soft, stroke: 0.7pt + grey)
  content((8.90, 6.90), [80 字节防篡改区块头哈希链（轻节点仅需同步块头）])

  card(draw, (0.40, 4.85), (5.55, 6.45),
    [#small[区块头 $k - 1$]\ #tiny[`PrevHash` | `Nonce`]\ #tiny[`MerkleRoot`]],
    bg: white, c: ink)

  card(draw, (6.40, 4.85), (11.65, 6.45),
    [#small[区块头 $k$]\ #tiny[`PrevHash = H(k-1)`]\ #tiny[`MerkleRoot` | `Nonce`]],
    bg: accent.lighten(90%), c: accent)

  card(draw, (12.20, 4.85), (17.40, 6.45),
    [#small[哈希指针防篡改约束]\ #tiny[改历史交易必致后续块头哈希全断]],
    bg: amb.lighten(91%), c: amb)

  line((6.40, 5.65), (5.55, 5.65), stroke: 0.95pt + accent, mark: arrow(accent))

  // 左下：默克尔树 O(log M) 轻节点包含证明
  rect((0.0, 0.0), (10.7, 4.35), radius: 0.16, fill: soft, stroke: 0.7pt + grey)
  content((5.35, 3.95), [默克尔树 SPV 包含证明（$O(log_2 M)$ 个兄弟哈希）])

  card(draw, (3.25, 2.85), (7.45, 3.55), [#small[块头 `MerkleRoot`]], bg: okc.lighten(89%), c: okc)

  card(draw, (0.65, 1.70), (4.65, 2.40), [#tiny[兄弟 `H01`（证明提供）]], bg: amb.lighten(89%), c: amb)
  card(draw, (6.05, 1.70), (10.05, 2.40), [#tiny[`H23`（轻节点重算）]], bg: white, c: okc)

  card(draw, (5.55, 0.45), (7.75, 1.20), [#tiny[目标交易 `Tx2`]], bg: accent.lighten(90%), c: accent)
  card(draw, (8.10, 0.45), (10.30, 1.20), [#tiny[兄弟 `H3`（证明）]], bg: amb.lighten(89%), c: amb)

  line((2.65, 2.40), (4.45, 2.85), stroke: 0.8pt + amb, mark: arrow(amb))
  line((8.05, 2.40), (6.25, 2.85), stroke: 0.8pt + okc, mark: arrow(okc))
  line((6.65, 1.20), (7.55, 1.70), stroke: 0.8pt + accent, mark: arrow(accent))
  line((9.20, 1.20), (8.45, 1.70), stroke: 0.8pt + amb, mark: arrow(amb))

  card(draw, (0.45, 0.45), (5.15, 1.20), [#tiny[1024 笔交易仅需 10 个哈希]], bg: white, c: grey)

  // 右下：UTXO 原子销毁模型
  rect((11.1, 0.0), (17.8, 4.35), radius: 0.16, fill: soft, stroke: 0.7pt + grey)
  content((14.45, 3.95), [UTXO 原子消费防双花])

  card(draw, (11.50, 2.65), (17.40, 3.50),
    [#tiny[旧输入 UTXO（Alice, 50）整笔销毁]],
    bg: bad.lighten(91%), c: bad)

  card(draw, (11.50, 1.50), (14.30, 2.25), [#tiny[新输出（Bob, 32）]], bg: okc.lighten(90%), c: okc)
  card(draw, (14.60, 1.50), (17.40, 2.25), [#tiny[找零（Alice, 17）]], bg: okc.lighten(90%), c: okc)

  line((13.30, 2.65), (12.90, 2.25), stroke: 0.8pt + ink, mark: arrow(ink))
  line((15.60, 2.65), (16.00, 2.25), stroke: 0.8pt + ink, mark: arrow(ink))

  card(draw, (11.50, 0.35), (17.40, 1.15),
    [#tiny[差额 1 归矿工，重引已毁输入即拒]],
    bg: white, c: accent)
})
