// 4.3.10 确定性智能合约燃气计量、重入防护与二层 Rollup 扩容架构示意图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左栏外框
  rect((0.0, 0.0), (6.80, 6.30), radius: 0.12, fill: soft, stroke: 0.6pt + grey)
  content((3.40, 5.98), [*确定性 EVM、燃气回滚与重入防护*])

  unit(draw, (0.25, 4.22), (6.55, 5.62),
    [*世界状态树（MPT）与确定性沙箱*\ #tiny[外部账户与合约存储统一编码为默克尔前缀树]\ #tiny[剥离浮点、本地时钟与网络套接字以保逐位收敛]],
    new: true)

  unit(draw, (0.25, 2.22), (6.55, 3.94),
    [*停机问题防御与燃气（Gas）原子回滚*\ #tiny[每条字节码按开销扣减预付燃气（如写存储 `SSTORE`）]\ #tiny[触发 `Out-of-Gas` 即刻中止并原子回滚合约状态快照]\ #tiny[已耗燃气费仍归提议者，阻断死循环拒绝服务攻击]],
    bg: amb.lighten(90%), c: amb)

  unit(draw, (0.25, 0.24), (6.55, 1.94),
    [*跨合约重入漏洞与检查生效交互准则*\ #tiny[脆弱顺序先外部转账触发恶意回调，趁未清零反复提款]\ #tiny[安全顺序（CEI）先校验并清零内部账本，再发起外部调用]],
    bg: okc.lighten(90%), c: okc)

  line((3.40, 4.22), (3.40, 3.94), stroke: 0.8pt + ink, mark: arrow(ink))
  line((3.40, 2.22), (3.40, 1.94), stroke: 0.8pt + ink, mark: arrow(ink))

  // 右栏外框
  rect((7.05, 0.0), (14.10, 6.30), radius: 0.12, fill: soft, stroke: 0.6pt + grey)
  content((10.575, 5.98), [*二层 Rollup 链下执行与链上验证解耦*])

  unit(draw, (7.30, 4.30), (13.85, 5.62),
    [*二层定序与证明集群（链下高吞吐执行）*\ #tiny[链下批量执行数千笔合约交易，仅将压缩交易批次]\ #tiny[与前后状态根 $(R_"old", R_"new")$ 发往一层锚定数据可用性]],
    new: true)

  unit(draw, (7.30, 1.96), (10.45, 3.96),
    [*Optimistic Rollup*\ #tiny[默认乐观采信新状态根]\ #tiny[设 `7` 天挑战期供全网核查]\ #tiny[遇作弊提交单步欺诈证明]\ #tiny[罚没质押并回滚非法批次]],
    bg: amb.lighten(90%), c: amb)

  unit(draw, (10.70, 1.96), (13.85, 3.96),
    [*ZK-Rollup*\ #tiny[链下生成零知识有效性证明]\ #tiny[`SNARK / STARK` 密码学担保]\ #tiny[一层合约低燃气常数级验算]\ #tiny[验证通过即刻获确定性终局]],
    bg: purp.lighten(92%), c: purp)

  unit(draw, (7.30, 0.24), (13.85, 1.62),
    [*一层主网共识与数据可用性底座（L1）*\ #tiny[免除全网节点逐笔重跑字节码，单笔结算成本大幅摊薄]\ #tiny[托管压缩批次数据并裁决证明，共享一层主网安全边界]],
    bg: okc.lighten(90%), c: okc)

  line((8.875, 4.30), (8.875, 3.96), stroke: 0.85pt + amb, mark: arrow(amb))
  line((12.275, 4.30), (12.275, 3.96), stroke: 0.85pt + purp, mark: arrow(purp))
  line((8.875, 1.96), (8.875, 1.62), stroke: 0.85pt + okc, mark: arrow(okc))
  line((12.275, 1.96), (12.275, 1.62), stroke: 0.85pt + okc, mark: arrow(okc))
})
