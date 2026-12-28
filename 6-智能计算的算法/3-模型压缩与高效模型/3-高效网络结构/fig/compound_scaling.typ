// 6.3.3 EfficientNet 单维度缩放饱和与三维复合缩放定律示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.96

  // 基线网络 + 三个单维缩放 + 复合缩放共 5 列
  let cw = 2.52
  let gap = 0.34

  let items = (
    (0, [*基线模型* \ （$phi = 0$）],
      [基准深度 $L$ \ 基准宽度 $C$ \ 分辨率 $H times W$],
      [移动端搜索所得 \ 轻量基线骨干 \ EfficientNet-B0],
      white, ink),
    (1, [*仅放大宽度* \ （仅增 $w$）],
      [深度保持 $L$ \ 通道扩为 $w C$ \ 分辨率保持不变],
      [浅层细节丰富 \ 缺乏深层感受野 \ 精度迅速饱和],
      warn.lighten(92%), warn),
    (2, [*仅放大深度* \ （仅增 $d$）],
      [层数扩为 $d L$ \ 通道保持 $C$ \ 分辨率保持不变],
      [极深网络难优化 \ 跨层梯度易退化 \ 边际收益递减],
      warn.lighten(92%), warn),
    (3, [*仅升分辨率* \ （仅增 $r$）],
      [层数与通道不变 \ 像素扩为 $r H times r W$ \ 算力按 $r^2$ 增长],
      [细粒度像素增多 \ 固定层数与通道 \ 难覆全局大目标],
      warn.lighten(92%), warn),
    (4, [*三维复合缩放* \ （统一系数 $phi$）],
      [$d = alpha^phi, space w = beta^phi$ \ $r = gamma^phi$ \ $alpha beta^2 gamma^2 approx 2$],
      [更大图像配更深层 \ 与更宽特征通道 \ 帕累托前沿最优],
      accent.lighten(88%), accent),
  )

  for (idx, title, spec, effect, bg_c, st_c) in items {
    let x = idx * (cw + gap)
    unit(draw, (x, 4.12), (x + cw, 5.18), tiny(title), bg: bg_c, c: st_c, w: 0.85pt)
    unit(draw, (x, 2.62), (x + cw, 3.92), tiny(spec), bg: white, c: st_c)
    line((x + cw / 2, 4.12), (x + cw / 2, 3.92), stroke: 0.7pt + st_c)
    line((x + cw / 2, 2.62), (x + cw / 2, 2.28), stroke: 0.75pt + st_c, mark: arrow(st_c))
    unit(draw, (x, 1.12), (x + cw, 2.28), tiny(effect), bg: bg_c, c: st_c)
  }

  unit(draw, (0, 0.02), (W, 0.92),
    tiny[复合缩放总算力倍率约为 $d dot w^2 dot r^2 = (alpha beta^2 gamma^2)^phi approx 2^phi$ \ 结合渐进式分辨率训练与早期融合卷积（EfficientNetV2）可同步加快收敛],
    bg: okc.lighten(92%), c: okc)
})
