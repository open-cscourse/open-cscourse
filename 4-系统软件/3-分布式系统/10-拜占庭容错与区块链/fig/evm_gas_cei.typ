#import "common.typ": *
#show: base

#canvas(length: 0.78cm, {
  import draw: *

  // 左栏：确定性虚拟机状态转移与燃气停机计费边界
  rect((0.0, 0.0), (8.5, 6.8), radius: 0.16, fill: soft, stroke: 0.7pt + grey)
  content((4.25, 6.36), [确定性 EVM 与燃气边界])

  card(draw, (0.45, 4.75), (8.05, 5.85),
    [#small[交易前快照 $R_"old"$]\ #tiny[禁浮点、时钟与外网保重放一致]],
    bg: accent.lighten(90%), c: accent)

  card(draw, (0.45, 2.95), (8.05, 4.15),
    [#small[逐指令扣减预付燃气]\ #tiny[`STEP` = 3，`SSTORE` = 5000]],
    bg: white, c: ink)

  line((4.25, 4.75), (4.25, 4.15), stroke: 0.85pt + accent, mark: arrow(accent))

  card(draw, (0.35, 0.40), (4.05, 2.30),
    [#small[正常停机]\ #tiny[提交新根 $R_"new"$]\ #tiny[退还未用燃气]],
    bg: okc.lighten(90%), c: okc)

  card(draw, (4.45, 0.40), (8.15, 2.30),
    [#small[燃气耗尽 `Out-of-Gas`]\ #tiny[回滚至 $R_"old"$]\ #tiny[照扣费防死循环]],
    bg: bad.lighten(91%), c: bad)

  line((3.05, 2.95), (2.20, 2.30), stroke: 0.85pt + okc, mark: arrow(okc))
  line((5.45, 2.95), (6.30, 2.30), stroke: 0.85pt + bad, mark: arrow(bad))

  // 右栏：跨合约重入漏洞与检查生效交互防护
  rect((8.9, 0.0), (17.7, 6.8), radius: 0.16, fill: soft, stroke: 0.7pt + grey)
  content((13.30, 6.36), [跨合约重入与 CEI 顺序])

  card(draw, (9.25, 3.50), (17.35, 5.85),
    [#small[脆弱顺序（先转账，后清零）]\ #tiny[1. 查余额 -> 2. 转账触发回调]\ #tiny[回调重入 `withdraw()` 抽干金库]],
    bg: bad.lighten(91%), c: bad)

  card(draw, (9.25, 0.40), (17.35, 2.80),
    [#small[CEI 顺序（先清零，再外部调用）]\ #tiny[1. 校验 -> 2. 存款归零 -> 3. 转账]\ #tiny[重入时余额已零而当场拦截]],
    bg: okc.lighten(90%), c: okc)

  line((13.30, 3.50), (13.30, 2.80), stroke: 0.85pt + okc, mark: arrow(okc))
})
