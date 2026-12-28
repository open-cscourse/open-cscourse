// 逐层全图推理的浅层内存尖峰对比按空间小块局部推进的分块推理（MCUNetV2）。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左栏：传统逐层全图推理
  rect((0.15, 0.15), (6.80, 5.50), radius: 0.12, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(35%))
  content((3.48, 5.18), [*传统逐层全图执行（浅层激活尖峰）*])

  content((3.48, 4.62), tiny[各层读写激活峰值（浅层整图同时驻留）])
  line((0.55, 2.05), (6.40, 2.05), stroke: 0.7pt + ink)
  line((0.55, 3.30), (6.40, 3.30), stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"))
  content((5.30, 3.52), tiny[#text(fill: warn)[*片上 SRAM 硬上限*]])

  rect((0.75, 2.05), (1.40, 4.22), fill: warn.lighten(75%), stroke: 0.7pt + warn)
  rect((1.65, 2.05), (2.30, 4.40), fill: warn.lighten(65%), stroke: 0.7pt + warn)
  rect((2.55, 2.05), (3.20, 3.10), fill: accent.lighten(80%), stroke: 0.7pt + accent)
  rect((3.45, 2.05), (4.10, 2.68), fill: accent.lighten(80%), stroke: 0.7pt + accent)
  rect((4.35, 2.05), (5.00, 2.45), fill: accent.lighten(80%), stroke: 0.7pt + accent)
  rect((5.25, 2.05), (5.90, 2.35), fill: accent.lighten(80%), stroke: 0.7pt + accent)

  content((1.08, 1.82), tiny[层 1])
  content((1.98, 1.82), tiny[层 2])
  content((2.88, 1.82), tiny[层 3])
  content((3.78, 1.82), tiny[层 4])
  content((4.68, 1.82), tiny[层 5])
  content((5.58, 1.82), tiny[深层])

  unit(draw, (0.38, 0.35), (6.58, 1.48),
    tiny[前两层高分辨率扩张张量超出 SRAM 上限数倍 \
         深层内存长期闲置，迫使全网缩减分辨率而损精度],
    bg: warn.lighten(93%), c: warn)

  // 右栏：分块局部推理 Patch-based Inference
  rect((7.20, 0.15), (13.85, 5.50), radius: 0.12, fill: grey.lighten(55%), stroke: 0.8pt + ink.lighten(35%))
  content((10.52, 5.18), [*按空间小块局部推理（Patch-based）*])

  rect((7.48, 2.45), (9.02, 4.05), fill: white, stroke: 0.7pt + ink)
  rect((7.68, 3.05), (8.50, 3.90), fill: warm.lighten(82%), stroke: 0.7pt + warm)
  rect((7.83, 3.20), (8.35, 3.75), fill: accent.lighten(75%), stroke: 0.8pt + accent)
  content((8.25, 2.15), tiny[输入重叠小块])
  content((8.25, 4.35), tiny[浅层阶段输入])

  rect((9.72, 3.05), (10.45, 3.80), fill: accent.lighten(82%), stroke: 0.8pt + accent)
  rect((10.78, 3.15), (11.36, 3.75), fill: accent.lighten(82%), stroke: 0.8pt + accent)
  content((10.55, 4.35), tiny[片上微型缓冲])
  content((10.55, 2.15), tiny[免存全图中间层])

  rect((12.05, 2.55), (13.45, 3.95), fill: white, stroke: 0.7pt + ink)
  line((12.40, 2.55), (12.40, 3.95), stroke: 0.4pt + ink.lighten(45%))
  line((12.75, 2.55), (12.75, 3.95), stroke: 0.4pt + ink.lighten(45%))
  line((13.10, 2.55), (13.10, 3.95), stroke: 0.4pt + ink.lighten(45%))
  line((12.05, 2.90), (13.45, 2.90), stroke: 0.4pt + ink.lighten(45%))
  line((12.05, 3.25), (13.45, 3.25), stroke: 0.4pt + ink.lighten(45%))
  line((12.05, 3.60), (13.45, 3.60), stroke: 0.4pt + ink.lighten(45%))
  rect((12.40, 3.25), (12.75, 3.60), fill: okcol.lighten(65%), stroke: 0.85pt + okcol)
  content((12.75, 4.35), tiny[拼接紧凑输出])
  content((12.75, 2.15), tiny[恢复深层逐层])

  line((8.53, 3.48), (9.68, 3.48), stroke: 0.8pt + accent, mark: arrow(accent))
  line((10.48, 3.45), (10.75, 3.45), stroke: 0.8pt + accent, mark: arrow(accent))
  line((11.39, 3.45), (12.36, 3.45), stroke: 0.8pt + okcol, mark: arrow(okcol))

  unit(draw, (7.42, 0.35), (13.62, 1.48),
    tiny[沿感受野取微小重叠输入块，片上串行算完浅层 \
         削平前几层内存尖峰，仅增约一成边界重复计算],
    bg: okcol.lighten(90%), c: okcol)
})
