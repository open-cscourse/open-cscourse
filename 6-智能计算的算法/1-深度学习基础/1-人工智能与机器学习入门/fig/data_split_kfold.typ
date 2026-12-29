// 6.1.1 训练-验证-测试三集严格隔离防数据泄漏与 K 折交叉验证。
#import "common.typ": *
#show: base
#canvas(length: 0.78cm, {
  import draw: *

  // 上半部：三集严格物理隔离 (0 .. 17.6, 3.9 .. 7.0)
  rect((0, 3.9), (17.6, 7.0), radius: 0.14, fill: grey.lighten(60%), stroke: 0.8pt + ink.lighten(30%))
  content((8.8, 6.58), anchor: "center", [*数据集三集物理隔离与防泄漏边界*])

  unit(draw, (0.45, 4.45), (6.55, 6.05),
    align(center)[*训练集*\ #tiny[梯度下降更新模型权重 $theta$]], new: true)
  unit(draw, (6.95, 4.45), (11.75, 6.05),
    align(center)[*验证集*\ #tiny[遴选阶数 $M$、步长 $eta$、正则 $lambda$]],
    bg: okc.lighten(91%), c: okc)

  // 红色物理隔离防泄漏屏障
  line((12.30, 4.15), (12.30, 6.25), stroke: (paint: bad, thickness: 1.1pt, dash: "dashed"))
  content((12.30, 4.12), anchor: "north", tiny(text(fill: bad)[严禁回传调参（阻断数据泄漏）]))

  unit(draw, (12.85, 4.45), (17.15, 6.05),
    align(center)[*封存测试集*\ #tiny[全部研发定型后单次盲测]],
    bg: bad.lighten(93%), c: bad)

  // 下半部：开发池内 5 折交叉验证 (0 .. 17.6, 0 .. 3.4)
  rect((0, 0), (17.6, 3.4), radius: 0.14, fill: white, stroke: 0.8pt + accent)
  content((8.8, 2.98), anchor: "center", text(fill: accent)[*小样本开发池内的 5 折交叉验证轮换评估*])

  let rows = ((2.00, 0, "第 1 轮"), (1.20, 1, "第 2 轮"), (0.40, 4, "第 5 轮"))
  for (ry, vfold, rlabel) in rows {
    content((1.40, ry + 0.30), anchor: "center", small(rlabel))
    for f in range(5) {
      let fx0 = 2.45 + f * 1.95
      let fx1 = fx0 + 1.80
      if f == vfold {
        unit(draw, (fx0, ry), (fx1, ry + 0.60), small(text(fill: okc)[*验证*]),
          bg: okc.lighten(88%), c: okc, w: 0.75pt)
      } else {
        unit(draw, (fx0, ry), (fx1, ry + 0.60), small[训练],
          bg: accent.lighten(93%), c: accent.lighten(25%), w: 0.65pt)
      }
    }
  }

  line((12.35, 1.50), (12.95, 1.50), stroke: 0.85pt + accent, mark: arrow(accent))
  unit(draw, (13.05, 0.55), (17.15, 2.45),
    align(center)[*5 轮验证误差取均值*\ #tiny[选出最优超参数 $lambda^star$ 后\ 在全开发池重训最终模型]],
    new: true)
})
