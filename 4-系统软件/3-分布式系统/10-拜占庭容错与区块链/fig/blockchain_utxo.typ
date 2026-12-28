// 4.3.10 比特币哈希链区块头、默克尔树 SPV 验证、UTXO 模型与分叉终局性示意图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左栏外框
  rect((0.0, 0.0), (6.80, 6.20), radius: 0.12, fill: soft, stroke: 0.6pt + grey)
  content((3.40, 5.88), [*哈希链、默克尔树 SPV 与 UTXO 账本*])

  // 两个相连区块头
  unit(draw, (0.25, 4.36), (3.15, 5.52),
    [*区块头 $k - 1$*\ #tiny[`PrevHash | Nonce`]\ #tiny[`MerkleRoot` (`80 B`)]],
    bg: white)

  unit(draw, (3.65, 4.36), (6.55, 5.52),
    [*区块头 $k$（含 PoW）*\ #tiny[`PrevHash = H(k-1)`]\ #tiny[`MerkleRoot` (`80 B`)]],
    new: true)

  line((3.65, 4.94), (3.15, 4.94), stroke: 0.9pt + accent, mark: arrow(accent))

  // 默克尔树 SPV 路径框
  rect((0.25, 1.96), (6.55, 4.12), radius: 0.10, fill: white, stroke: 0.7pt + accent)
  content((3.40, 3.86), [#small[*默克尔树 SPV 审计路径（$O(log_2 M)$ 个哈希）*]])

  unit(draw, (1.85, 3.12), (4.95, 3.58), [#tiny[*`MerkleRoot`*]], bg: okc.lighten(88%), c: okc)
  unit(draw, (0.55, 2.54), (2.95, 2.96), [#tiny[*兄弟 `H01`（证明）*]], bg: amb.lighten(88%), c: amb)
  unit(draw, (3.85, 2.54), (6.25, 2.96), [#tiny[`H23`（逐级重算）]], bg: soft)
  unit(draw, (3.45, 2.04), (4.80, 2.42), [#tiny[*目标 `Tx2`*]], new: true)
  unit(draw, (5.00, 2.04), (6.35, 2.42), [#tiny[*兄弟 `H3`*]], bg: amb.lighten(88%), c: amb)

  line((1.75, 2.96), (2.85, 3.12), stroke: 0.7pt + amb, mark: arrow(amb))
  line((5.05, 2.96), (3.95, 3.12), stroke: 0.7pt + okc, mark: arrow(okc))
  line((4.12, 2.42), (4.75, 2.54), stroke: 0.7pt + accent, mark: arrow(accent))
  line((5.67, 2.42), (5.35, 2.54), stroke: 0.7pt + amb, mark: arrow(amb))

  // UTXO 转移框
  unit(draw, (0.25, 0.24), (6.55, 1.72),
    [*未花费交易输出（UTXO）原子消费*\ #tiny[核验签名并整笔销毁旧 `UTXO(Alice, 50)`，防二次花费]\ #tiny[铸造 `UTXO(Bob, 32)` 与找零 `17`，差额 `1` 作手续费]],
    bg: okc.lighten(90%), c: okc)

  // 右栏外框
  rect((7.05, 0.0), (14.10, 6.20), radius: 0.12, fill: soft, stroke: 0.6pt + grey)
  content((10.575, 5.88), [*最长链分叉收敛与权益证明终局演进*])

  // 分叉收敛框
  rect((7.30, 2.28), (13.85, 5.52), radius: 0.10, fill: white, stroke: 0.7pt + accent)
  content((10.575, 5.24), [#small[*工作量证明并发分叉与最大累计工作量胜出*]])

  unit(draw, (7.50, 3.70), (8.80, 4.40), [#tiny[*父块 `B0`*]], bg: soft)

  // 上支胜出主链
  unit(draw, (9.25, 4.24), (10.65, 4.88), [#tiny[*`B1a`* 付 `Bob`]], bg: okc.lighten(88%), c: okc)
  unit(draw, (11.00, 4.24), (12.25, 4.88), [#tiny[*`B2a`* 延伸]], bg: okc.lighten(88%), c: okc)
  unit(draw, (12.60, 4.24), (13.65, 4.88), [#tiny[*`B3a`* 主链]], bg: okc.lighten(82%), c: okc)

  // 下支废弃孤块
  unit(draw, (9.25, 3.08), (11.10, 3.72), [#tiny[#text(fill: warn)[*`B1b`* 双花孤块]]], bg: warn.lighten(90%), c: warn)

  line((9.25, 4.56), (8.80, 4.15), stroke: 0.8pt + okc, mark: arrow(okc))
  line((11.00, 4.56), (10.65, 4.56), stroke: 0.8pt + okc, mark: arrow(okc))
  line((12.60, 4.56), (12.25, 4.56), stroke: 0.8pt + okc, mark: arrow(okc))
  line((9.25, 3.40), (8.80, 3.92), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"), mark: arrow(warn))

  content((10.575, 2.74), [#tiny[攻击算力 $q < 50%$ 时逆转 $z$ 确认概率随深度指数衰减]])
  content((10.575, 2.45), [#tiny[$q = 10%, z = 6$ 时追赶逆转率仅 `0.024%`]])

  // PoS 与 BFT 混合终局框
  unit(draw, (7.30, 0.24), (13.85, 2.04),
    [*权益证明（PoS）与混合 BFT 确定性终局*\ #tiny[以质押代币取代算力能耗，随机抽签委员会出块投票]\ #tiny[叠加 `2/3` 质押权重 BFT 检查点与双签罚没（Slashing）]\ #tiny[封堵无利害关系多链双签，提供分钟级不可逆终局]],
    bg: purp.lighten(92%), c: purp)
})
