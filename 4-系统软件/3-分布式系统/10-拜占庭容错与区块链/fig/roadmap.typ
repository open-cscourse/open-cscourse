// 4.3.10 开篇逻辑结构导图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  unit(draw, (0.0, 3.45), (13.90, 4.15),
    [#small[*承接 4.3.3 至 4.3.4 崩溃容错状态机复制、4.3.9 开放对等网络与 9.1.4 密码学哈希签名*]],
    bg: soft, c: ink.lighten(35%), w: 0.6pt)

  unit(draw, (0.00, 1.12), (4.30, 3.05),
    [*一、拜占庭容错与 PBFT*\ #tiny[恶意篡改与双面发包模型]\ #tiny[$N >= 3f + 1$ 法定人数交集下界]\ #tiny[PBFT 三阶段协议与 HotStuff 线性化]],
    bg: white)

  unit(draw, (4.80, 1.12), (9.10, 3.05),
    [*二、比特币与区块链*\ #tiny[女巫攻击防御与工作量证明]\ #tiny[哈希链、默克尔树 SPV 与 UTXO]\ #tiny[最长链概率终局性与权益证明演进]],
    new: true)

  unit(draw, (9.60, 1.12), (13.90, 3.05),
    [*三、智能合约与去中心化应用*\ #tiny[账户状态树与确定性虚拟机 EVM]\ #tiny[停机问题、燃气计量与原子回滚]\ #tiny[重入防护、预言机与二层 Rollup 扩容]],
    bg: okc.lighten(90%), c: okc)

  line((4.30, 2.08), (4.80, 2.08), stroke: 1.0pt + accent, mark: arrow(accent))
  line((9.10, 2.08), (9.60, 2.08), stroke: 1.0pt + accent, mark: arrow(accent))

  line((2.15, 3.45), (2.15, 3.05), stroke: 0.8pt + ink.lighten(30%), mark: arrow(ink.lighten(30%)))
  line((6.95, 3.45), (6.95, 3.05), stroke: 0.8pt + ink.lighten(30%), mark: arrow(ink.lighten(30%)))
  line((11.75, 1.12), (11.75, 0.76), stroke: 0.9pt + okc, mark: arrow(okc))

  unit(draw, (0.0, 0.05), (13.90, 0.76),
    [#small[*从受控许可域跨机构防篡改账本，贯通至开放无许可广域网的可验证状态机复制闭环*]],
    bg: okc.lighten(92%), c: okc, w: 0.6pt)
})
