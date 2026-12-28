// 7.4.6 注意力核函数开篇逻辑结构导图。
#import "common.typ": *
#show: base
#canvas(length: 1cm, {
  import draw: *
  let bw = 3.09
  let gap = 0.58
  let W = 4 * bw + 3 * gap  // 14.10 cm

  unit(draw, (0, 5.05), (W, 6.02),
    align(center)[*问题起点（承接 7.4.2 分块矩阵乘、7.4.4 在线归约与 7.4.5 块级编程）*\
      #small[标准注意力实例化 $N times N$ 分数矩阵受困于显存墙，长上下文与小批次解码又面临并行度及启动间隙瓶颈]],
    bg: warn.lighten(92%), c: warn, w: 0.85pt)

  line((bw / 2, 5.05), (bw / 2, 4.42), stroke: 0.85pt + ink, mark: arrow(ink))

  let cols = (
    (0 * (bw + gap), [一、破除二次方显存墙], [*在线归约与分块注意力*],
      [在线 Softmax 递推公式 \ 片上重缩放与零矩阵落地 \ 因果剪枝与解码切分合并]),
    (1 * (bw + gap), [二、压榨异步硬件算力], [*注意力微架构演进*],
      [循环翻转与延迟除法缩放 \ 异步搬运与双路乒乓流水 \ 低精度旋转与头组打包]),
    (2 * (bw + gap), [三、适配真实推理负载], [*动态调度与稀疏变体*],
      [变长与三角任务负载均衡 \ 分页与块稀疏键值跳块 \ 块级模板与分块线性注意]),
    (3 * (bw + gap), [四、跨越单算子边界], [*持久化巨核与超优化*],
      [常驻核心动态任务拉取 \ 全层计算通信巨型核函数 \ 三层图空间概率指纹搜索]),
  )

  for (x, tag, title, detail) in cols {
    content((x + bw / 2, 4.20), anchor: "center", tiny(text(fill: accent)[*#tag*]))
    unit(draw, (x, 1.80), (x + bw, 3.95),
      align(center)[#text(fill: accent)[#title] \ #v(3pt) #tiny(detail)],
      new: true, w: 0.9pt)
  }

  let labels = ([硬件\ 演进], [场景\ 拓展], [全层\ 融合])
  for i in range(3) {
    let x_from = (i + 1) * bw + i * gap
    let x_to = (i + 1) * (bw + gap)
    line((x_from + 0.03, 2.88), (x_to - 0.03, 2.88), stroke: 0.85pt + accent, mark: arrow(accent))
    content(((x_from + x_to) / 2, 3.35), anchor: "center", align(center, tiny(text(fill: accent)[#labels.at(i)])))
  }

  let x_last = 3 * (bw + gap) + bw / 2
  line((x_last, 1.80), (x_last, 1.18), stroke: 0.85pt + ink, mark: arrow(ink))
  content((x_last - 0.15, 1.49), anchor: "east", tiny[支撑长上下文训练与低延迟服务])

  unit(draw, (0, 0.10), (W, 1.15),
    align(center)[*衔接 7.4.7 稀疏混合专家核函数与第 8 章大模型推理系统*\
      #small[分块注意力、分页稀疏键值缓存与持久化巨型核函数共同构成现代大模型训练与在线服务的核心算子底座]],
    new: false, w: 0.85pt)
})
