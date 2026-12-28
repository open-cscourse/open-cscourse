// Chinchilla 等算力预算损失曲线与推理感知过度训练权衡对比图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左图 等算力曲线 IsoFLOP 与最优分配前沿
  rect((0, 0.55), (6.90, 5.85), radius: 0.12, stroke: 0.85pt + ink, fill: white)
  content((3.45, 5.50), anchor: "center", small[*固定训练算力 $C = 6 N D$ 的等算力损失曲线*])

  line((0.95, 1.35), (6.55, 1.35), stroke: 0.8pt + ink, mark: arrow(ink))
  line((0.95, 1.35), (0.95, 5.05), stroke: 0.8pt + ink, mark: arrow(ink))
  content((3.72, 0.95), anchor: "center", tiny[参数量对数 $log_(10) N$（同曲线右移则词元数 $D$ 反比减少）])
  content((0.85, 4.85), anchor: "east", tiny[损失\ $L$])

  bezier((1.35, 4.75), (4.25, 4.70), (2.35, 3.68), (3.25, 3.68), stroke: 0.95pt + ink.lighten(35%))
  content((4.32, 4.68), anchor: "west", tiny[小算力 $C_1$])
  circle((2.80, 3.94), radius: 0.08, fill: accent, stroke: none)

  bezier((1.95, 4.10), (5.00, 4.05), (3.05, 2.82), (3.92, 2.82), stroke: 1.05pt + ink.lighten(15%))
  content((5.08, 4.02), anchor: "west", tiny[中算力 $C_2$])
  circle((3.48, 3.12), radius: 0.08, fill: accent, stroke: none)

  bezier((2.60, 3.42), (5.75, 3.36), (3.75, 1.98), (4.62, 1.98), stroke: 1.15pt + ink)
  content((5.80, 3.34), anchor: "west", tiny[大算力 $C_3$])
  circle((4.18, 2.28), radius: 0.09, fill: accent, stroke: none)

  line((2.42, 4.34), (4.35, 1.92), stroke: (paint: accent, thickness: 1.1pt, dash: "dashed"))
  content((4.18, 1.70), anchor: "west", tiny(text(fill: accent)[*$N_("opt") prop C^(0.5)$ ($D / N approx 20$)*]))

  content((1.88, 2.45), anchor: "center", tiny(text(fill: ok_col)[模型偏小\ 词元充足]))
  content((5.65, 2.52), anchor: "center", tiny(text(fill: warn)[参数偏大\ 数据欠拟合]))

  // 右图 等目标损失线上的训练最优与推理感知过度训练对比
  let dx = 7.22
  rect((dx, 0.55), (W, 5.85), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(97%))
  content((dx + 3.49, 5.50), anchor: "center", small(text(fill: accent)[*固定目标损失下的全生命周期总算力权衡*]))

  unit(draw, (dx + 0.26, 4.14), (W - 0.26, 5.16),
    tiny[*全生命周期总算力* $C_("total") = 6 N D_("train") + 2 N D_("infer")$\ 目标损失同为 $L = 1.974$，累计服务词元 $D_("infer") = 200"T"$],
    bg: white, c: accent, w: 0.75pt)

  unit(draw, (dx + 0.26, 2.24), (dx + 3.28, 3.98),
    tiny[*训练算力最优点*\ 参数 $N approx 72.3"B"$\ 训练 $D approx 1.33"T"$\ 词参比 $approx 18.4$\ 单次推理开销高],
    bg: white, c: ink, w: 0.75pt)

  line((dx + 3.32, 3.11), (dx + 3.64, 3.11), stroke: 0.9pt + warn, mark: arrow(warn))

  unit(draw, (dx + 3.68, 2.24), (W - 0.26, 3.98),
    tiny[*推理感知过训练点*\ 参数 $N = 18.0"B"$（缩 $4 times$）\ 训练 $D approx 24.1"T"$\ 词参比 $approx 1340$\ 在线推理降本 $75%$],
    new: true, w: 0.85pt)

  unit(draw, (dx + 0.26, 0.74), (W - 0.26, 2.08),
    tiny[*现代开源基座取舍（Llama 3 8B / Qwen2.5 7B）*\ 用十余万亿词元过度训练紧凑小模型，虽提高单次预训练\ 投入，却显著降低在线显存占用、首词延迟与服务总算力],
    bg: ok_col.lighten(92%), c: ok_col, w: 0.75pt)

  content((W / 2, 0.18), anchor: "center",
    small[训练最优要求参数与词元同步等比扩张，计入海量在线推理请求后最优解显著移向过度训练的小模型])
})
