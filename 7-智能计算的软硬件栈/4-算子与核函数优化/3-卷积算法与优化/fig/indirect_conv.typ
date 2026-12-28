// 7.4.3 端侧零拷贝指针表间接卷积（Indirect Convolution）与量化零点预计算微内核。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 14.20

  // 左：NHWC 原地输入与单份零向量
  rect((0.0, 1.38), (4.22, 5.45), radius: 0.12, fill: grey.lighten(45%), stroke: 0.75pt + ink)
  content((2.11, 5.12), anchor: "center", [*原地 `NHWC` 输入与零向量*])

  unit(draw, (0.24, 4.02), (3.98, 4.70),
    tiny[像素 $(0, 0)$ 连续 $C_"in"$ 通道切片],
    new: false, w: 0.75pt)
  unit(draw, (0.24, 3.22), (3.98, 3.90),
    tiny[像素 $(0, 1)$ 连续 $C_"in"$ 通道切片],
    new: false, w: 0.75pt)
  unit(draw, (0.24, 2.42), (3.98, 3.10),
    tiny[像素 $(h, w) dots$ 原地驻留零复制],
    new: false, w: 0.75pt)
  unit(draw, (0.24, 1.50), (3.98, 2.28),
    tiny[*共享零向量* `zero_vec` \ （全局单份，长度 $C_"in"$）],
    bg: warn.lighten(90%), c: warn, w: 0.8pt)

  // 中：轻量指针间接查找表
  rect((4.72, 1.38), (9.32, 5.45), radius: 0.12, fill: accent.lighten(95%), stroke: 0.8pt + accent)
  content((7.02, 5.12), anchor: "center", text(fill: accent)[*轻量指针间接表（Indirection）*])

  unit(draw, (4.94, 3.88), (9.10, 4.70),
    tiny[窗口偏移 `k=0`（越界填充位） \ $->$ 指向共享 `zero_vec`],
    bg: warn.lighten(92%), c: warn, w: 0.75pt)
  unit(draw, (4.94, 2.92), (9.10, 3.74),
    tiny[窗口偏移 `k=1`（合法像素位） \ $->$ 指向像素 $(0, 0)$ 基址],
    new: true, w: 0.75pt)
  unit(draw, (4.94, 1.52), (9.10, 2.76),
    tiny[仅 $(N H_"out" W_"out") times (K_H K_W)$ 项\
      表长与 $C_"in"$ 无关，缩小约 $C_"in"$ 倍\
      形状不变时仅初始化阶段构造一次],
    bg: white, c: accent, w: 0.75pt)

  // 指针连线
  line((4.94, 4.29), (4.01, 1.89), stroke: (paint: warn, thickness: 0.8pt, dash: "dashed"), mark: arrow(warn))
  line((4.94, 3.33), (4.01, 4.36), stroke: 0.85pt + accent, mark: arrow(accent))

  // 右：端侧无分支微内核与量化抵消
  rect((9.82, 1.38), (W, 5.45), radius: 0.12, fill: okc.lighten(94%), stroke: 0.8pt + okc)
  content((12.01, 5.12), anchor: "center", text(fill: okc)[*端侧微内核与量化抵消*])

  line((9.35, 3.42), (9.78, 3.42), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (10.02, 3.34), (14.00, 4.70),
    tiny[*无分支流式点积微内核*\
      按指针向量化读连续 $C_"in"$ 通道\
      内层循环省去越界分支与地址乘加],
    bg: white, c: okc, w: 0.8pt)

  unit(draw, (10.02, 1.52), (14.00, 3.12),
    tiny[*非对称 `int8` 零点离线抵消*\
      保持纯 8 位乘加 $sum q_x q_w$ 不拓宽\
      补偿 $-z_x sum q_w + K z_x z_w$ 折入偏置],
    bg: white, c: okc, w: 0.8pt)

  // 底部总结
  unit(draw, (0.0, 0.14), (W, 1.12),
    tiny[*移动端与嵌入式推理核心收益（以 XNNPACK 为代表）*\
      无需开辟数兆字节的显式 Im2Col 缓冲区，任意步幅、膨胀与填充均零拷贝统一支持，契合端侧狭小片上缓存],
    new: false, w: 0.8pt)
})
