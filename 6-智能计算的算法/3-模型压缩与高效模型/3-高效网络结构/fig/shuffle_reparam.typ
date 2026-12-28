// 6.3.3 ShuffleNet 通道混洗与 RepVGG 训练多分支到推理单路结构重参数化对照图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let W = 13.95

  // 左框：分组卷积与通道混洗 (0 .. 6.65)
  rect((0, 0), (6.65, 6.02), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((3.32, 5.68), anchor: "center", [*分组逐点卷积与无参数通道混洗（ShuffleNet）*])

  let cols = (warn.lighten(75%), accent.lighten(75%), okc.lighten(75%))
  let strokes = (warn, accent, okc)

  // 第 1 层：3 组输入通道 (G=3, M=3 共 9 个小格)
  content((1.02, 4.98), anchor: "center", tiny[*组卷积输出*])
  for g in range(3) {
    for m in range(3) {
      let idx = g * 3 + m
      let x0 = 1.95 + idx * 0.48
      rect((x0, 4.72), (x0 + 0.42, 5.22), radius: 0.05, fill: cols.at(g), stroke: 0.65pt + strokes.at(g))
      content((x0 + 0.21, 4.97), anchor: "center", tiny[$#(g + 1)$])
    }
  }

  // 转置重排箭头
  line((4.10, 4.66), (4.10, 4.06), stroke: 0.85pt + accent, mark: arrow(accent))
  content((4.20, 4.36), anchor: "west", tiny(text(fill: accent)[`(G, M)` 转置 `(M, G)`]))

  // 第 2 层：混洗后通道排列
  content((1.02, 3.68), anchor: "center", tiny[*通道混洗后*])
  for out_g in range(3) {
    for src_g in range(3) {
      let pos = out_g * 3 + src_g
      let x0 = 1.95 + pos * 0.48
      rect((x0, 3.42), (x0 + 0.42, 3.92), radius: 0.05, fill: cols.at(src_g), stroke: 0.65pt + strokes.at(src_g))
      content((x0 + 0.21, 3.67), anchor: "center", tiny[$#(src_g + 1)$])
    }
    let gx0 = 1.92 + out_g * 1.44
    rect((gx0, 3.36), (gx0 + 1.41, 3.98), radius: 0.06, fill: none, stroke: (paint: ink, thickness: 0.6pt, dash: "dashed"))
  }

  line((4.10, 3.32), (4.10, 2.82), stroke: 0.85pt + ink, mark: arrow(ink))
  unit(draw, (0.25, 1.60), (6.40, 2.78),
    tiny[*下一层分组卷积* \ 每组均同时接收来自第 $1, 2, 3$ 组的特征通道 \ 以零附加参数消除分组卷积的信息隔离],
    new: true)

  unit(draw, (0.25, 0.22), (6.40, 1.40),
    tiny[*ShuffleNetV2 真机延迟四准则* \ 进出通道等宽降访存；慎用过大分组数 \ 削减并行碎片分支；合并逐元素小算子],
    bg: white)

  // 右框：RepVGG 结构重参数化 (6.95 .. 13.95)
  rect((6.95, 0), (W, 6.02), radius: 0.12, fill: grey.lighten(55%), stroke: 0.75pt + ink.lighten(35%))
  content((10.45, 5.68), anchor: "center", [*训练多分支与推理单路重参数化（RepVGG）*])

  // 左列：训练期三分支
  content((8.56, 5.18), anchor: "center", tiny[*训练期三分支块*])
  unit(draw, (7.20, 4.42), (9.92, 4.95), tiny[*输入特征 $X$*], bg: white)

  unit(draw, (7.16, 2.95), (8.04, 3.98), tiny[$3 times 3$ \ 卷积 \ + BN], new: true)
  unit(draw, (8.12, 2.95), (9.00, 3.98), tiny[$1 times 1$ \ 卷积 \ + BN], new: true)
  unit(draw, (9.08, 2.95), (9.96, 3.98), tiny[恒等 \ 映射 \ + BN], new: true)

  for xk in (7.60, 8.56, 9.52) {
    line((xk, 4.42), (xk, 3.98), stroke: 0.7pt + ink, mark: arrow(ink))
    line((xk, 2.95), (xk, 2.42), stroke: 0.7pt + ink, mark: arrow(ink))
  }
  unit(draw, (7.20, 1.76), (9.92, 2.42), tiny[三路输出相加 + ReLU], bg: warn.lighten(90%), c: warn)

  // 等价变换箭头
  line((10.02, 3.46), (10.88, 3.46), stroke: 1.0pt + okc, mark: arrow(okc))
  content((10.45, 3.92), anchor: "center", tiny(text(fill: okc)[*线性折叠* \ *补零相加*]))

  // 右列：推理期单路 3x3
  content((12.34, 5.18), anchor: "center", tiny(text(fill: okc)[*推理期等价单路*]))
  unit(draw, (10.94, 4.42), (13.74, 4.95), tiny[*输入特征 $X$*], bg: white)
  line((12.34, 4.42), (12.34, 4.02), stroke: 0.85pt + okc, mark: arrow(okc))
  unit(draw, (10.94, 2.75), (13.74, 4.02),
    tiny[*单个融合 $3 times 3$ 卷积* \ $W_"eq" = W_3 + "pad"(W_1) + I_0$ \ $b_"eq" = b_3 + b_1 + b_0$],
    bg: okc.lighten(88%), c: okc, w: 0.9pt)
  line((12.34, 2.75), (12.34, 2.42), stroke: 0.85pt + okc, mark: arrow(okc))
  unit(draw, (10.94, 1.76), (13.74, 2.42), tiny[单路直接激活 ReLU], bg: okc.lighten(88%), c: okc)

  unit(draw, (7.16, 0.22), (13.74, 1.40),
    tiny[训练期多分支提供丰富梯度捷径；推理期零误差合并为 \ 单一密集 $3 times 3$ 核，省去分支驻留内存与多核调度开销],
    bg: okc.lighten(92%), c: okc)
})
