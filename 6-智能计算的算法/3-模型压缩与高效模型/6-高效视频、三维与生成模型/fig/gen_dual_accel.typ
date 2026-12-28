// 6.3.6 图像生成模型单步局部编辑稀疏更新与多步采样蒸馏双维加速图。
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 上半区 单步空间稀疏增量推理 SIGE
  rect((0.0, 3.15), (13.85, 5.90), radius: 0.12, fill: grey.lighten(55%), stroke: 0.8pt + ink)
  content((6.925, 5.58), [*维度一 单步空间计算压缩（以局部编辑稀疏增量引擎 SIGE 为例）*])

  unit(
    draw, (0.20, 3.40), (3.22, 5.05),
    tiny[*原图激活缓存* \ 预存各层 $X_"orig", Y_"orig"$ \ 仅局部小掩码被编辑 \ 背景区域完全未变动],
    bg: white,
  )
  line((3.24, 4.22), (3.58, 4.22), stroke: 0.9pt + accent, mark: arrow(accent))

  unit(
    draw, (3.60, 3.40), (6.68, 5.05),
    tiny[*差分掩码分块定位* \ 计算 $Delta X = X_"edit" - X_"orig"$ \ 标记非零变动活跃块 \ 跳过零差分静态分块],
    new: true,
  )
  line((6.70, 4.22), (7.04, 4.22), stroke: 0.9pt + accent, mark: arrow(accent))

  unit(
    draw, (7.06, 3.40), (10.22, 5.05),
    tiny[*紧凑收集与稀疏算子* \ 收集活跃块拼小批次 \ 仅对活跃块执行卷积 \ 乘加随活跃面积缩减],
    new: true,
  )
  line((10.24, 4.22), (10.58, 4.22), stroke: 0.9pt + accent, mark: arrow(accent))

  unit(
    draw, (10.60, 3.40), (13.65, 5.05),
    tiny[*散布累加还原输出* \ $Y_"edit" = Y_"orig" + Delta Y$ \ 线性算子零误差等价 \ 结合低比特量化加速],
    bg: okcol.lighten(90%), c: okcol,
  )

  // 下半区 采样步数与双路引导蒸馏压缩
  rect((0.0, 0.0), (13.85, 2.90), radius: 0.12, fill: grey.lighten(55%), stroke: 0.8pt + ink)
  content((6.925, 2.58), [*维度二 迭代采样步数与双路无分类器引导蒸馏压缩*])

  // 朴素双路 50 步
  unit(
    draw, (0.20, 1.42), (6.68, 2.25),
    tiny[*朴素多步 CFG 采样（100 次骨干求值 NFE）* \ 50 个串行去噪步，每步执行条件与无条件双路前向],
    bg: warn.lighten(92%), c: warn,
  )
  line((6.71, 1.83), (7.15, 1.83), stroke: 0.9pt + accent, mark: arrow(accent))
  unit(
    draw, (7.17, 1.42), (13.65, 2.25),
    tiny[*免训练高阶常微分方程求解器 DPM-Solver* \ 解析积分半线性结构线性项，免重训压至 10 至 20 步],
    bg: white,
  )

  // 蒸馏后单路 1 至 4 步
  unit(
    draw, (0.20, 0.25), (6.68, 1.15),
    tiny[*无分类器引导蒸馏（双路合二为一）* \ 引导强度 $w$ 编码为条件，单次前向拟合双路输出],
    new: true,
  )
  line((6.71, 0.70), (7.15, 0.70), stroke: 0.9pt + okcol, mark: arrow(okcol))
  unit(
    draw, (7.17, 0.25), (13.65, 1.15),
    tiny[*一致性模型与分布匹配蒸馏（1 至 4 次求值 NFE）* \ 沿概率流轨迹直映起点 $x_0$，求值次数降 25 至 100 倍],
    bg: okcol.lighten(90%), c: okcol,
  )
})
