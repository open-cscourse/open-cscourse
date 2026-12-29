#import "common.typ": *

#show: fig_page

#cetz.canvas(length: 0.78cm, {
  import cetz.draw: *

  // 卡片 1：独立草稿小模型
  rect((0, 0.2), (5.2, 6.2), radius: 4pt, fill: panel, stroke: 0.7pt + border)
  content((2.6, 5.75), text(size: 8.5pt, fill: ink)[(a) 独立草稿小模型])

  rect((0.35, 4.3), (4.85, 5.1), radius: 3pt, fill: white, stroke: 0.7pt + border)
  content((2.6, 4.7), text(size: 8pt)[目标大模型（独立权重）])

  rect((0.35, 2.5), (4.85, 3.6), radius: 3pt, fill: accent_light, stroke: 0.7pt + accent)
  content((2.6, 3.22), text(size: 8pt, fill: accent)[同族小模型自回归连猜])
  content((2.6, 2.78), text(size: 7.5pt, fill: muted)[词元序列 $x_t -> x_(t+1) -> x_(t+2)$])
  line((2.6, 3.6), (2.6, 4.3), stroke: 0.7pt + accent, mark: (end: ">", size: 0.12))

  content((2.6, 1.15), text(size: 7.5pt, fill: bad)[需双份 KV 缓存，词表须严格对齐])

  // 卡片 2：Medusa 并行解码头
  rect((5.8, 0.2), (11.0, 6.2), radius: 4pt, fill: panel, stroke: 0.7pt + border)
  content((8.4, 5.75), text(size: 8.5pt, fill: ink)[(b) Medusa 并行多头])

  rect((6.3, 4.3), (10.5, 5.1), radius: 3pt, fill: white, stroke: 0.7pt + border)
  content((8.4, 4.7), text(size: 8pt)[目标顶层隐特征 $f_t$])

  for k in range(3) {
    let hx = 6.35 + k * 1.45
    rect((hx, 2.5), (hx + 1.2, 3.45), radius: 2.5pt, fill: accent_light, stroke: 0.7pt + accent)
    content((hx + 0.6, 2.98), text(size: 7.5pt, fill: ink)[头 #(k + 1)])
    line((8.4, 4.3), (hx + 0.6, 3.45), stroke: 0.7pt + accent, mark: (end: ">", size: 0.11))
  }

  content((8.4, 1.15), text(size: 7.5pt, fill: bad)[各头互不见采样结果，无条件独立])

  // 卡片 3：EAGLE 特征级自回归
  rect((11.6, 0.2), (17.2, 6.2), radius: 4pt, fill: accent_light, stroke: 0.8pt + accent)
  content((14.4, 5.75), text(size: 8.5pt, fill: accent)[(c) EAGLE 特征自回归])

  rect((11.9, 4.3), (16.9, 5.1), radius: 3pt, fill: white, stroke: 0.7pt + accent)
  content((14.4, 4.7), text(size: 8pt)[拼接特征与词嵌入 $(f_t, e_(t+1))$])

  rect((11.9, 2.55), (16.9, 3.65), radius: 3pt, fill: white, stroke: 0.8pt + good)
  content((14.4, 3.28), text(size: 8pt, fill: good)[单层草稿网络预测 $hat(f)_(t+2)$])
  content((14.4, 2.82), text(size: 7.5pt, fill: ink)[复用冻结嵌入层与目标 LM 头])
  line((14.4, 4.3), (14.4, 3.65), stroke: 0.7pt + good, mark: (end: ">", size: 0.12))

  content((14.4, 1.15), text(size: 7.5pt, fill: good)[消除采样随机歧义，参数占 1% 至 3%])
})
