// 权重初始化方差缩放对比（梯度消失、梯度爆炸与 Kaiming 守恒）及残差恒等梯度通路示意图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.96

  // 左半框：深层连乘下的三种初始化方差命运
  rect((0, 0.58), (7.60, 5.75), radius: 0.12, stroke: 0.85pt + ink, fill: grey.lighten(55%))
  content((3.80, 5.42), anchor: "center", [*深层 ReLU 网络逐层方差传播对比*])

  unit(draw, (0.26, 4.02), (7.34, 5.10),
    tiny[*方差过大（如 $"Var"(W) = 4 / d_("in")$，每层放大 $2$ 倍）*\ 第 $l$ 层激活方差按 $2^l$ 指数暴涨，引发数值溢出与梯度爆炸],
    bg: warn.lighten(92%), c: warn, w: 0.75pt)

  unit(draw, (0.26, 2.45), (7.34, 3.82),
    tiny[*Kaiming / He 方差守恒（$"Var"(W) = 2 / d_("in")$）*\ 因子 $2$ 精确补偿 ReLU 负半轴置零损失的一半二阶矩能量\ $"Var"(z^{(l)}) approx "Var"(z^{(l-1)})$，数十层前向激活与反向梯度平稳],
    new: true, w: 0.85pt)

  unit(draw, (0.26, 0.82), (7.34, 2.25),
    tiny[*方差过小（如固定标准差 $0.01$，每层缩小至约 $1/10$）*\ 第 $10$ 层激活方差坍缩十余个数量级，深层梯度消失停滞\ 对称激活（Tanh / 线性）无半轴截断则取 Xavier $"Var"(W) = 1 / d_("in")$],
    bg: white, c: ink, w: 0.75pt)

  // 右半框：残差跳层连接构造恒等梯度高速公路
  let rx = 7.82
  rect((rx, 0.58), (W, 5.75), radius: 0.12, stroke: 0.85pt + accent, fill: accent.lighten(96%))
  content((rx + 3.07, 5.42), anchor: "center", text(fill: accent)[*残差连接与恒等梯度通路*])

  // 绘制 x^{(l)} -> F(x^{(l)}) + x^{(l)} -> x^{(l+1)}
  unit(draw, (rx + 1.85, 4.35), (rx + 4.40, 5.05),
    tiny[*输入表示 $x^{(l)}$*], bg: white, c: ink, w: 0.75pt)

  unit(draw, (rx + 0.35, 2.80), (rx + 3.45, 3.88),
    tiny[*残差分支 $F(x^{(l)})$*\ 归一化 + 线性 + 激活], new: true, w: 0.8pt)

  // 恒等捷径右侧绕行
  circle((rx + 3.13, 2.15), radius: 0.24, fill: white, stroke: 0.9pt + accent)
  content((rx + 3.13, 2.15), anchor: "center", [*$+$*])

  line((rx + 2.40, 4.35), (rx + 1.90, 3.88), stroke: 0.8pt + ink, mark: arrow(ink))
  line((rx + 1.90, 2.80), (rx + 2.92, 2.28), stroke: 0.8pt + ink, mark: arrow(ink))
  // 恒等直通线（加粗绿色/青色）
  line((rx + 3.90, 4.35), (rx + 5.10, 4.35), (rx + 5.10, 2.15), (rx + 3.37, 2.15),
    stroke: 1.15pt + accent, mark: arrow(accent))
  content((rx + 5.18, 3.30), anchor: "west", tiny(text(fill: accent)[恒等\ 捷径]))

  // 反向梯度虚线自下而上直通
  line((rx + 5.55, 2.15), (rx + 5.55, 4.35),
    stroke: (paint: warn, thickness: 0.95pt, dash: "dashed"), mark: arrow(warn))

  unit(draw, (rx + 0.28, 0.82), (W - 0.28, 1.76),
    tiny[*雅可比矩阵含单位阵项 $I$*\ $(partial x^{(l+1)}) / (partial x^{(l)}) = I + (partial F(x^{(l)})) / (partial x^{(l)})$，梯度可无损直达浅层],
    bg: white, c: accent, w: 0.75pt)

  content((W / 2, 0.18), anchor: "center",
    small[恰当的方差缩放把训练起点的信号控制在稳态区间，残差恒等通路则在全训练周期内防止深层连乘梯度衰减])
})
