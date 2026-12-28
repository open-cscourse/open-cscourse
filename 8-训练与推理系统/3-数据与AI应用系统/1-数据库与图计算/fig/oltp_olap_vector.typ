// 8.3.1 行式 OLTP、列式 OLAP 与向量 ANN 索引（IVF-PQ 与 HNSW）结构对比图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 左栏 行式 OLTP 对比列式 OLAP (x: 0.0 .. 4.55, y: 0.0 .. 6.70)
  rect((0.0, 0.0), (4.55, 6.70), radius: 0.12, fill: soft, stroke: 0.8pt + accent)
  content((2.275, 6.38), anchor: "center", text(weight: "bold", fill: accent, [行式 OLTP 对比列式 OLAP]))

  // 上半 OLTP 行存页
  unit(draw, (0.20, 5.32), (4.35, 6.04), bg: accent.lighten(92%), c: accent, [
    #tiny[*OLTP 行式页（AoS 存整行）*\ 点查与行修改仅触碰单个数据页]
  ])
  unit(draw, (0.20, 4.65), (2.22, 5.18), bg: white, c: accent, tiny[`[id1|域A|820]`])
  unit(draw, (2.33, 4.65), (4.35, 5.18), bg: white, c: accent, tiny[`[id2|域A|510]`])
  unit(draw, (0.20, 3.80), (4.35, 4.52), bg: white, c: ink, [
    #tiny[SQL 优化器做关系代数谓词下推\ 按直方图估算代价挑索引与连接]
  ])

  line((0.20, 3.56), (4.35, 3.56), stroke: (paint: grey.darken(25%), thickness: 0.7pt, dash: "dashed"))

  // 下半 OLAP 列存块
  unit(draw, (0.20, 2.70), (4.35, 3.40), bg: okc.lighten(92%), c: okc, [
    #tiny[*OLAP 列式块（SoA 按列存放）*\ 聚合统计仅读目标列，跳过无关列]
  ])
  unit(draw, (0.20, 1.44), (1.48, 2.56), bg: white, c: okc, [
    #tiny[*编号列*\ `1, 2, 3`\ 位打包]
  ])
  unit(draw, (1.58, 1.44), (2.96, 2.56), bg: white, c: okc, [
    #tiny[*领域列*\ `(域A,×3)`\ 游程字典]
  ])
  unit(draw, (3.06, 1.44), (4.35, 2.56), bg: okc.lighten(90%), c: okc, [
    #tiny[*长度列*\ `820,510`\ `SIMD` 扫]
  ])
  unit(draw, (0.20, 0.20), (4.35, 1.28), bg: white, c: ink, [
    #tiny[同列类型齐一带来高压缩比\ 按千行批装入一级缓存并行归约]
  ])

  // 中栏 IVF-PQ 倒排乘积量化 (x: 4.82 .. 9.38, y: 0.0 .. 6.70)
  rect((4.82, 0.0), (9.38, 6.70), radius: 0.12, fill: soft, stroke: 0.8pt + amb)
  content((7.10, 6.38), anchor: "center", text(weight: "bold", fill: amb, [IVF-PQ 倒排文件乘积量化]))

  unit(draw, (5.02, 5.10), (9.18, 6.04), bg: amb.lighten(92%), c: amb, [
    #tiny[*第一步 粗量化聚类桶剪枝*\ 空间切为 $C$ 个质心桶\ 查询仅扫最近 `nprobe` 个桶]
  ])
  unit(draw, (5.02, 4.34), (6.32, 4.94), bg: grey, c: grey.darken(30%), tiny[桶 `1` 跳过])
  unit(draw, (6.45, 4.34), (7.75, 4.94), bg: amb.lighten(88%), c: amb, tiny[*桶 `2` 命中*])
  unit(draw, (7.88, 4.34), (9.18, 4.94), bg: amb.lighten(88%), c: amb, tiny[*桶 `5` 命中*])

  line((7.10, 4.34), (7.10, 3.96), stroke: 0.8pt + amb, mark: arrow(amb))

  unit(draw, (5.02, 2.74), (9.18, 3.96), bg: white, c: amb, [
    #tiny[*第二步 子空间码本有损压缩*\ $768$ 维切为 $M=48$ 个正交子空间\ 每段量化为 `256` 质心码本 `1 B` 索引\ 单条向量压缩至仅占 `48 B`]
  ])
  unit(draw, (5.02, 2.02), (6.00, 2.56), bg: amb.lighten(92%), c: amb, tiny[`c1=17`])
  unit(draw, (6.08, 2.02), (7.06, 2.56), bg: amb.lighten(92%), c: amb, tiny[`c2=204`])
  unit(draw, (7.14, 2.02), (8.12, 2.56), bg: amb.lighten(92%), c: amb, tiny[`...`])
  unit(draw, (8.20, 2.02), (9.18, 2.56), bg: amb.lighten(92%), c: amb, tiny[`c48=91`])

  line((7.10, 2.02), (7.10, 1.62), stroke: 0.8pt + amb, mark: arrow(amb))

  unit(draw, (5.02, 0.20), (9.18, 1.62), bg: white, c: ink, [
    #tiny[*第三步 非对称距离查表累加*\ 预计算查询与码本质心 $48 times 256$ 表\ 每候选仅需 $48$ 次查表加法估距]
  ])

  // 右栏 HNSW 分层可导航小世界图 (x: 9.65 .. 14.20, y: 0.0 .. 6.70)
  rect((9.65, 0.0), (14.20, 6.70), radius: 0.12, fill: soft, stroke: 0.8pt + purp)
  content((11.925, 6.38), anchor: "center", text(weight: "bold", fill: purp, [HNSW 分层可导航小世界图]))

  // 第 2 层 (y: 4.98..5.98)
  rect((9.88, 4.98), (13.98, 5.98), radius: 0.08, fill: white, stroke: 0.65pt + purp)
  content((10.05, 5.74), anchor: "west", tiny[*顶层 L2*])
  circle((10.55, 5.32), radius: 0.16, fill: purp.lighten(75%), stroke: 0.8pt + purp)
  content((10.55, 5.32), tiny[入])
  circle((12.85, 5.32), radius: 0.16, fill: warn.lighten(80%), stroke: 0.8pt + warn)
  line((10.71, 5.32), (12.69, 5.32), stroke: 1.0pt + warn, mark: arrow(warn))
  content((11.75, 5.56), tiny[长程快跳])

  // 第 1 层 (y: 3.56..4.60)
  rect((9.88, 3.56), (13.98, 4.60), radius: 0.08, fill: white, stroke: 0.65pt + purp)
  content((10.05, 4.36), anchor: "west", tiny[*中层 L1*])
  circle((10.55, 3.92), radius: 0.13, fill: grey, stroke: 0.6pt + ink)
  circle((11.75, 3.92), radius: 0.13, fill: grey, stroke: 0.6pt + ink)
  circle((12.85, 3.92), radius: 0.14, fill: purp.lighten(80%), stroke: 0.8pt + purp)
  circle((13.55, 3.92), radius: 0.14, fill: warn.lighten(80%), stroke: 0.8pt + warn)
  line((10.68, 3.92), (11.62, 3.92), stroke: 0.5pt + grey.darken(35%))
  line((11.88, 3.92), (12.71, 3.92), stroke: 0.5pt + grey.darken(35%))
  line((12.85, 5.16), (12.85, 4.06), stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
  line((12.99, 3.92), (13.41, 3.92), stroke: 1.0pt + warn, mark: arrow(warn))

  // 第 0 层 (y: 1.98..3.18)
  rect((9.88, 1.98), (13.98, 3.18), radius: 0.08, fill: purp.lighten(94%), stroke: 0.75pt + purp)
  content((10.05, 2.94), anchor: "west", tiny[*底层 L0 全量近邻图*])
  circle((10.45, 2.38), radius: 0.12, fill: white, stroke: 0.6pt + ink)
  circle((11.25, 2.38), radius: 0.12, fill: white, stroke: 0.6pt + ink)
  circle((12.05, 2.38), radius: 0.12, fill: white, stroke: 0.6pt + ink)
  circle((12.85, 2.38), radius: 0.13, fill: okc.lighten(75%), stroke: 0.85pt + okc)
  circle((13.55, 2.38), radius: 0.13, fill: purp.lighten(80%), stroke: 0.8pt + purp)
  circle((13.20, 2.82), radius: 0.13, fill: warn, stroke: 0.8pt + warn)
  content((13.20, 2.82), text(fill: white, size: 5.8pt, [Q]))
  line((13.55, 3.78), (13.55, 2.51), stroke: (paint: warn, thickness: 0.85pt, dash: "dashed"), mark: arrow(warn))
  line((13.42, 2.38), (12.98, 2.38), stroke: 1.0pt + okc, mark: arrow(okc))
  line((10.57, 2.38), (11.13, 2.38), stroke: 0.5pt + grey.darken(35%))
  line((11.37, 2.38), (11.93, 2.38), stroke: 0.5pt + grey.darken(35%))
  line((12.17, 2.38), (12.72, 2.38), stroke: 0.5pt + grey.darken(35%))

  unit(draw, (9.88, 0.20), (13.98, 1.68), bg: white, c: ink, [
    #tiny[*概率跳表分层加有界度近邻图*\ 高层贪心快跳逼近目标邻域\ 底层凭 `efSearch` 队列调召回与延迟]
  ])
})
