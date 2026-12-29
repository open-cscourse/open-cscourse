#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：开放网络女巫威胁
  rect((0.0, 0.0), (5.0, 7.0), radius: 0.16, fill: soft, stroke: 0.7pt + grey)
  content((2.50, 6.55), [开放网络女巫威胁])

  card(draw, (0.45, 4.90), (4.55, 6.00),
    [#small[单台攻击主机]\ #tiny[零成本伪造密钥]],
    bg: bad.lighten(90%), c: bad)

  card(draw, (0.35, 2.90), (2.30, 3.75), [#tiny[假身份 1]], bg: white, c: bad)
  card(draw, (2.70, 2.90), (4.65, 3.75), [#tiny[假身份 $K$]], bg: white, c: bad)

  line((1.85, 4.90), (1.35, 3.75), stroke: 0.8pt + bad, mark: arrow(bad))
  line((3.15, 4.90), (3.65, 3.75), stroke: 0.8pt + bad, mark: arrow(bad))

  card(draw, (0.35, 0.35), (4.65, 2.10),
    [#tiny[按节点计票破 $1/3$ 上限]\ #tiny[投票须绑定稀缺资源]],
    bg: bad.lighten(93%), c: bad)

  // 右上：中本聪工作量证明最长链
  rect((5.4, 3.75), (17.7, 7.0), radius: 0.16, fill: soft, stroke: 0.7pt + grey)
  content((11.55, 6.58), [工作量证明（PoW）最长链概率终局])

  card(draw, (5.80, 4.65), (7.65, 5.55), [#small[父块 `B0`]], bg: white, c: ink)

  card(draw, (8.40, 5.35), (10.90, 6.10), [#tiny[`B1a` 正常支付]], bg: okc.lighten(90%), c: okc)
  card(draw, (11.60, 5.35), (14.10, 6.10), [#tiny[`B2a` 算力延伸]], bg: okc.lighten(90%), c: okc)
  card(draw, (14.80, 5.35), (17.25, 6.10), [#tiny[`B3a` 胜出主链]], bg: okc.lighten(83%), c: okc)

  card(draw, (8.40, 4.05), (11.30, 4.85), [#tiny[`B1b` 双花孤块]], bg: bad.lighten(91%), c: bad)

  line((8.40, 5.72), (7.65, 5.25), stroke: 0.85pt + okc, mark: arrow(okc))
  line((11.60, 5.72), (10.90, 5.72), stroke: 0.85pt + okc, mark: arrow(okc))
  line((14.80, 5.72), (14.10, 5.72), stroke: 0.85pt + okc, mark: arrow(okc))
  line((8.40, 4.45), (7.65, 4.95), stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"), mark: arrow(bad))

  card(draw, (11.75, 4.05), (17.25, 4.85),
    [#tiny[10% 算力 6 确认逆转率 0.024%]],
    bg: white, c: okc)

  // 右下：权益证明与双签罚没
  rect((5.4, 0.0), (17.7, 3.45), radius: 0.16, fill: soft, stroke: 0.7pt + grey)
  content((11.55, 3.02), [权益证明（PoS）检查点与罚没])

  card(draw, (5.80, 0.35), (9.35, 2.50),
    [#small[1. 质押准入]\ #tiny[按权重抽签出块]\ #tiny[免除高耗能挖矿]],
    bg: accent.lighten(90%), c: accent)

  card(draw, (9.85, 0.35), (13.40, 2.50),
    [#small[2. 检查点投票]\ #tiny[集齐 $2/3$ 签名]\ #tiny[分钟级确定终局]],
    bg: purp.lighten(91%), c: purp)

  card(draw, (13.90, 0.35), (17.30, 2.50),
    [#small[3. 双签罚没]\ #tiny[双投留签名铁证]\ #tiny[销毁作恶质押金]],
    bg: amb.lighten(90%), c: amb)

  line((9.35, 1.42), (9.85, 1.42), stroke: 0.85pt + accent, mark: arrow(accent))
  line((13.40, 1.42), (13.90, 1.42), stroke: 0.85pt + purp, mark: arrow(purp))
})
