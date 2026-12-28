// 4.3.10 拜占庭容错 3f+1 交集下界、PBFT 三阶段协议与 HotStuff 线性通信演进示意图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左栏外框
  rect((0.0, 0.0), (6.75, 6.20), radius: 0.12, fill: soft, stroke: 0.6pt + grey)
  content((3.375, 5.88), [*法定人数交集下界 $N >= 3f + 1$*])

  unit(draw, (0.25, 4.02), (6.50, 5.54),
    [#small[*反例 $N = 3, f = 1$（法定人数 `2`）*]\ #tiny[交集 $|Q_1 inter Q_2| = 2 + 2 - 3 = 1$，可为恶意节点]\ #tiny[$R_2$ 向 ${R_0, R_2}$ 投 `A`，向 ${R_1, R_2}$ 投 `B`]\ #tiny[两侧均凑满 `2` 票独立提交，引发状态脑裂]],
    bg: warn.lighten(92%), c: warn)

  unit(draw, (0.25, 2.12), (6.50, 3.74),
    [#small[*正解 $N = 4, f = 1$（法定人数 $2f + 1 = 3$）*]\ #tiny[活性至多等待 $N - f$ 台响应，防恶意静默阻塞]\ #tiny[交集 $|Q_1 inter Q_2| = 2(N - f) - N >= f + 1$]\ #tiny[剔除 $f$ 台双面节点后，必含至少 `1` 台诚实见证者]],
    bg: okc.lighten(90%), c: okc)

  unit(draw, (0.25, 0.24), (3.25, 1.84),
    [*崩溃容错 CFT*\ #tiny[节点仅停机或丢包]\ #tiny[交集含 `1` 节点即可]\ #tiny[$N >= 2f + 1$（`3` 容 `1`）]],
    bg: white)

  unit(draw, (3.50, 0.24), (6.50, 1.84),
    [*拜占庭容错 BFT*\ #tiny[节点可伪造双面报文]\ #tiny[交集须含 `f+1` 节点]\ #tiny[$N >= 3f + 1$（`4` 容 `1`）]],
    new: true)

  // 右栏外框
  rect((7.05, 0.0), (14.10, 6.20), radius: 0.12, fill: soft, stroke: 0.6pt + grey)
  content((10.575, 5.88), [*PBFT 三阶段广播与 HotStuff 星型演进*])

  // PBFT 时序区
  rect((7.30, 2.12), (13.85, 5.54), radius: 0.10, fill: white, stroke: 0.7pt + accent)
  content((10.575, 5.26), [#small[*PBFT 正常态三阶段（$N = 4$，`R3` 为拜占庭节点）*]])

  // 四条节点生命线标签
  content((7.78, 4.60), [#tiny[*主 `R0`*]])
  content((7.78, 4.00), [#tiny[*备 `R1`*]])
  content((7.78, 3.40), [#tiny[*备 `R2`*]])
  content((7.78, 2.80), [#tiny[#text(fill: warn)[*恶 `R3`*]]])

  line((8.25, 4.60), (13.60, 4.60), stroke: 0.6pt + ink.lighten(40%))
  line((8.25, 4.00), (13.60, 4.00), stroke: 0.6pt + ink.lighten(40%))
  line((8.25, 3.40), (13.60, 3.40), stroke: 0.6pt + ink.lighten(40%))
  line((8.25, 2.80), (13.60, 2.80), stroke: (paint: warn.lighten(30%), thickness: 0.6pt, dash: "dashed"))

  // 阶段标注留足横向间距
  content((8.95, 4.88), [#tiny[`Pre-Prepare`]])
  content((10.75, 4.88), [#tiny[`Prepare` $O(N^2)$]])
  content((12.70, 4.88), [#tiny[`Commit` $O(N^2)$]])

  // Pre-Prepare 扇出
  line((8.40, 4.60), (9.55, 4.00), stroke: 0.8pt + accent, mark: arrow(accent))
  line((8.40, 4.60), (9.55, 3.40), stroke: 0.8pt + accent, mark: arrow(accent))
  line((8.40, 4.60), (9.55, 2.80), stroke: 0.8pt + accent, mark: arrow(accent))

  // Prepare 全员互发
  line((9.85, 4.00), (11.35, 4.60), stroke: 0.75pt + okc, mark: arrow(okc))
  line((9.85, 4.00), (11.35, 3.40), stroke: 0.75pt + okc, mark: arrow(okc))
  line((9.85, 3.40), (11.35, 4.60), stroke: 0.75pt + okc, mark: arrow(okc))
  line((9.85, 3.40), (11.35, 4.00), stroke: 0.75pt + okc, mark: arrow(okc))
  line((9.85, 2.80), (11.35, 3.40), stroke: (paint: warn, thickness: 0.7pt, dash: "dashed"), mark: arrow(warn))

  // Commit 全员互发
  line((11.75, 4.60), (13.35, 4.00), stroke: 0.75pt + purp, mark: arrow(purp))
  line((11.75, 4.00), (13.35, 4.60), stroke: 0.75pt + purp, mark: arrow(purp))
  line((11.75, 3.40), (13.35, 4.00), stroke: 0.75pt + purp, mark: arrow(purp))
  line((11.75, 4.00), (13.35, 3.40), stroke: 0.75pt + purp, mark: arrow(purp))

  content((10.575, 2.38), [#tiny[`Prepare` 锁同视图唯一序，`Commit` 保跨视图切换安全]])

  // HotStuff 底部对比框
  unit(draw, (7.30, 0.24), (13.85, 1.84),
    [*HotStuff 门限签名星型聚合与流水线*\ #tiny[备份节点投票经主节点聚合为 $O(1)$ 法定人数证书 QC]\ #tiny[单轮通信由全互连 $O(N^2)$ 降至线性 $O(N)$]],
    bg: purp.lighten(92%), c: purp)
})
