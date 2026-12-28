// 6.3.3 高效网络结构开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.08
  let gap = 0.54
  let W = 4 * bw + 3 * gap  // 13.94 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*问题起点（承接 6.1.4、6.2.6 与 6.3.1 至 6.3.2）*\
      #small[事后量化与剪枝受限于重型骨干的固有瓶颈，端侧设备亟需原生兼顾低算力、低访存与高表征容量的网络结构]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、解耦空间与通道], [*轻量卷积与倒置残差*],
      [深度可分离卷积算力拆解 \ 倒置残差与线性瓶颈保护 \ 挤压激励与通用倒置瓶颈]),
    (1 * (bw + gap), [二、对齐真机访存延迟], [*混洗重参数与复合缩放*],
      [分组逐点卷积与通道混洗 \ 四条访存准则与重参数化 \ 深度宽度分辨率协同缩放]),
    (2 * (bw + gap), [三、融合局部与全局], [*卷积注意力混合骨干*],
      [端侧全局注意力二次瓶颈 \ 早期局部卷积晚期注意力 \ 线性复杂度可分离注意力]),
    (3 * (bw + gap), [四、挖掘输入空间冗余], [*动态词元稀疏与合并*],
      [自然图像背景块高度冗余 \ 可微掩码动态词元剪除 \ 二分软匹配词元合并加速]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([延迟\ 校准], [长程\ 建模], [动态\ 加速])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[构成自动搜索原语])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接 6.3.4 神经架构搜索与 6.3.5 微型机器学习*\
      #small[人工提炼的倒置瓶颈、重参数化与混合原语直接构成硬件感知架构搜索空间及微控制器极低内存骨干]],
    new: false, w: 0.85pt)
})
