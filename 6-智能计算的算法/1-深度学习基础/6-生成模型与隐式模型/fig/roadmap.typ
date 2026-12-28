// 6.1.6 生成模型与隐式模型开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.12
  let gap = 0.58
  let W = 4 * bw + 3 * gap  // 14.22 cm

  unit(draw, (0, 5.05), (W, 5.98),
    align(center)[*问题起点（承接 6.1.1 至 6.1.5 判别模型与显式计算图）*\
      #small[从条件预测 $p(y | x)$ 转向高维分布采样 $p(x)$，并从固定层数显式展开拓展至隐式不动点与优化层]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、潜变量与博弈], [*变分下界与生成对抗*],
      [配分函数难解挑战 \ VAE 下界与重参数化 \ GAN 博弈与 WGAN]),
    (1 * (bw + gap), [二、逐步去噪传输], [*扩散模型与流匹配*],
      [闭式高斯前向加噪 \ 噪声预测与反向采样 \ DDIM 与直线流匹配]),
    (2 * (bw + gap), [三、谱系与可控性], [*潜空间与多模态演进*],
      [潜空间压缩扩散架构 \ 无分类器引导与控制 \ 自回归与扩散对比]),
    (3 * (bw + gap), [四、隐式均衡计算], [*不动点层与可微优化*],
      [深度均衡层 $z^star = f_theta (z^star, x)$ \ 隐函数定理常数显存 \ 可微凸规划 KKT 求导]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([多步\ 分解], [条件\ 控制], [范式\ 拓展])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[收束 6.1 深度学习基础])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接 6.2 大模型算法与 6.2.6 多模态生成*\
      #small[自回归概率链式分解与潜空间扩散流匹配共同奠定现代大语言模型与统一多模态生成模型的算法基石]],
    new: false, w: 0.85pt)
})
