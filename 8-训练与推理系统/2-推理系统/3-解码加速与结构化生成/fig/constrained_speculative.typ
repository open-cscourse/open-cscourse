#import "common.typ": *

#show: fig_page

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // 上轨：草稿受限推进
  content((0.2, 6.0), anchor: "west", text(size: 8.5pt, fill: ink)[1. 草稿侧同步施加掩码并推进文法栈（避免猜出非法语法词元浪费预算）])

  let sx = (0.6, 4.8, 9.0, 13.2)
  let slabels = ("状态 S0", "状态 S1", "状态 S2", "状态 S3")
  let tlabels = ([猜 $x_1$（合 S0 掩码）], [猜 $x_2$（合 S1 掩码）], [猜 $x_3$（合 S2 掩码）])

  for i in range(4) {
    let x0 = sx.at(i)
    let is_roll = i == 3
    rect(
      (x0, 4.6),
      (x0 + 2.2, 5.45),
      radius: 3pt,
      fill: if is_roll { bad_light } else { accent_light },
      stroke: 0.8pt + if is_roll { bad } else { accent },
    )
    content((x0 + 1.1, 5.02), text(size: 8pt, fill: ink)[#slabels.at(i)])
    if i < 3 {
      line((x0 + 2.2, 5.02), (sx.at(i + 1), 5.02), stroke: 0.7pt + accent, mark: (end: ">", size: 0.12))
      content((x0 + 3.1, 5.35), text(size: 7pt, fill: muted)[advance])
      content((x0 + 3.1, 4.3), text(size: 7.5pt, fill: accent)[#tlabels.at(i)])
    }
  }

  // 下轨：目标并行验证、拒绝回滚与受限残差重采样
  content((0.2, 3.2), anchor: "west", text(size: 8.5pt, fill: ink)[2. 目标并行验证与拒绝回滚（回退至状态 S2，在 S2 合法子空间内残差重采样）])

  rect((0.6, 1.5), (3.8, 2.5), radius: 3pt, fill: good_light, stroke: 0.8pt + good)
  content((2.2, 2.0), text(size: 8pt, fill: good)[验证通过 $x_1, x_2$])

  // 回滚弧线 S3 -> S2
  line((14.3, 4.6), (14.3, 2.5), stroke: (paint: bad, thickness: 0.8pt, dash: "dashed"), mark: (end: ">", size: 0.12))
  rect((12.4, 1.5), (16.4, 2.5), radius: 3pt, fill: bad_light, stroke: 0.8pt + bad)
  content((14.4, 2.15), text(size: 8pt, fill: bad)[位置 3 采样拒绝])
  content((14.4, 1.75), text(size: 7.5pt, fill: ink)[调用 rollback(1) 退回 S2])

  line((12.4, 2.0), (11.2, 2.0), stroke: 0.8pt + bad, mark: (end: ">", size: 0.13))
  rect((4.6, 1.4), (11.2, 2.6), radius: 3pt, fill: accent_light, stroke: 0.8pt + accent)
  content((7.9, 2.2), text(size: 8pt, fill: accent)[按 S2 掩码约束重采合法 $x'_3$])
  content((7.9, 1.72), text(size: 7.5pt, fill: ink)[推进至新状态 $S'_3$，语法与分布双无损])
})
