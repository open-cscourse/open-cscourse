// 6.3.3 卷积—注意力混合四阶段金字塔与二分软匹配词元合并 ToMe 示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.95

  // 上半部：四阶段卷积-注意力混合骨干 (y: 2.95 .. 5.65)
  rect((0, 2.95), (W, 5.65), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((W / 2, 5.34), anchor: "center", [*卷积与视觉自注意力混合分阶段金字塔（MobileViT / EfficientFormer / FastViT）*])

  let stages = (
    (0.25, 2.85, [*输入图像* \ $224 times 224 times 3$ \ 像素密集网格], white, ink),
    (3.15, 6.25, [*阶段 1 至 2（高分辨率）* \ 倒置瓶颈或重参数化卷积 \ 注入平移等变局部偏置 \ 规避 $O(N^2)$ 注意力爆炸], accent.lighten(90%), accent),
    (6.55, 10.35, [*阶段 3 至 4（低分辨率）* \ $14 times 14$ 或 $7 times 7$ 紧凑网格 \ MobileViT 展开注意力或 \ $O(N)$ 可分离自注意力捕获全局], okc.lighten(88%), okc),
    (10.60, 13.72, [*多任务预测头* \ 分类、检测与分割 \ 兼具端侧毫秒级延迟 \ 与全局上下文感受野], white, ink),
  )

  for i in range(stages.len()) {
    let (x0, x1, txt, bg_c, st_c) = stages.at(i)
    unit(draw, (x0, 3.22), (x1, 4.95), tiny(txt), bg: bg_c, c: st_c, w: 0.85pt)
    if i < stages.len() - 1 {
      let nx0 = stages.at(i + 1).at(0)
      line((x1, 4.08), (nx0, 4.08), stroke: 0.85pt + ink, mark: arrow(ink))
    }
  }

  // 下半部：二分软匹配词元合并 ToMe (y: 0 .. 2.72)
  rect((0, 0), (W, 2.72), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((W / 2, 2.42), anchor: "center", [*推理期动态视觉词元合并（Token Merging 二分软匹配）*])

  unit(draw, (0.25, 0.32), (3.35, 2.05),
    tiny[*原始图像块词元（$N$ 个）* \ 大片蓝天草地背景词元 \ 余弦特征高度相似冗余 \ 前景目标词元特征独特],
    bg: white)
  line((3.35, 1.18), (3.70, 1.18), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (3.70, 0.32), (7.15, 2.05),
    tiny[*奇偶二分集合 $A$ 与 $B$* \ 偶数位归 $A$，奇数位归 $B$ \ 为每个 $a in A$ 寻找 $B$ 中 \ 最相似目标（免全矩阵排序）],
    new: true)
  line((7.15, 1.18), (7.50, 1.18), stroke: 0.85pt + accent, mark: arrow(accent))

  unit(draw, (7.50, 0.32), (10.85, 2.05),
    tiny[*保留前 $r$ 条高相似度边* \ 按词元覆盖权重 $s$ 加权平均 \ $overline(x) = (s_b x_b + s_a x_a) / (s_b + s_a)$ \ 同步累加权重 $s_b <- s_b + s_a$],
    bg: okc.lighten(88%), c: okc, w: 0.85pt)
  line((10.85, 1.18), (11.15, 1.18), stroke: 0.85pt + okc, mark: arrow(okc))

  unit(draw, (11.15, 0.32), (13.72, 2.05),
    tiny[*压缩序列（$N - r$ 个）* \ 逐层递减词元长度 \ 配合比例注意力修正 \ 免重训吞吐提升约 $2$ 倍],
    bg: white, c: okc)
})
