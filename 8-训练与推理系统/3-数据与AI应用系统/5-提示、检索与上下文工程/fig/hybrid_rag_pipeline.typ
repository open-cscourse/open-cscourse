// 8.3.5 混合检索增强生成（Hybrid RAG）两阶段精排与分段解耦评测流水线图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 离线父子分块与双库构建带 (y: 5.75 .. 7.85)
  rect((0.0, 5.75), (14.2, 7.85), radius: 0.12, fill: soft, stroke: 0.75pt + accent)
  content((7.10, 7.55), anchor: "center", text(weight: "bold", fill: accent, [离线索引阶段（结构感知父子分块与稀疏稠密双路建库）]))

  unit(draw, (0.25, 5.98), (3.85, 7.22), bg: white, c: accent, [
    #small[*版面解析与递归切分*]\
    #tiny[按标题语法树与表格边界切出\ 保留完整指代语境的父块]
  ])
  line((3.85, 6.60), (4.30, 6.60), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (4.30, 5.98), (8.45, 7.22), bg: accent.lighten(92%), c: accent, [
    #small[*滑动重叠子块与父子映射*]\
    #tiny[父块内切高信噪比重叠子块建索引\ 记录子块到父块的映射表]
  ])
  line((8.45, 6.88), (8.95, 6.88), stroke: 0.8pt + amb, mark: arrow(amb))
  line((8.45, 6.28), (8.95, 6.28), stroke: 0.8pt + purp, mark: arrow(purp))

  unit(draw, (8.95, 6.64), (13.95, 7.24), bg: amb.lighten(92%), c: amb, [
    #tiny[*BM25 稀疏倒排索引*（精准匹配型号、错误码与专有名词）]
  ])
  unit(draw, (8.95, 5.94), (13.95, 6.54), bg: purp.lighten(92%), c: purp, [
    #tiny[*双编码器稠密向量库*（8.3.1 HNSW / IVF-PQ 捕捉同义泛化）]
  ])

  // 在线检索-融合-精排-生成带 (y: 1.75 .. 5.45)
  rect((0.0, 1.75), (14.2, 5.45), radius: 0.12, fill: soft, stroke: 0.75pt + ink)
  content((7.10, 5.15), anchor: "center", text(weight: "bold", fill: ink, [在线推理阶段（查询改写、多路 RRF 融合、交叉编码精排与父块回填生成）]))

  unit(draw, (0.22, 2.35), (2.72, 4.65), bg: white, c: ink, [
    #small[*查询改写扩展*]\
    #tiny[指代消解拆子问\ HyDE 假设文档\ 图结构多跳邻域]
  ])

  line((2.72, 4.00), (3.15, 4.25), stroke: 0.8pt + amb, mark: arrow(amb))
  line((2.72, 3.00), (3.15, 2.75), stroke: 0.8pt + purp, mark: arrow(purp))

  unit(draw, (3.15, 3.72), (5.85, 4.80), bg: amb.lighten(92%), c: amb, [
    #small[*BM25 稀疏粗排*]\
    #tiny[词频饱和长度归一\ 毫秒级取前 $K_1$ 块]
  ])
  unit(draw, (3.15, 2.12), (5.85, 3.20), bg: purp.lighten(92%), c: purp, [
    #small[*ANN 稠密粗排*]\
    #tiny[高维向量近邻路由\ 毫秒级取前 $K_1$ 块]
  ])

  line((5.85, 4.25), (6.28, 3.75), stroke: 0.8pt + amb, mark: arrow(amb))
  line((5.85, 2.66), (6.28, 3.25), stroke: 0.8pt + purp, mark: arrow(purp))

  unit(draw, (6.28, 2.35), (8.82, 4.65), bg: white, c: accent, [
    #small[*RRF 倒数融合*]\
    #tiny[$sum_m 1 / (k + "rank"_m (d))$\ 免跨模型分数校准\ 合并多路粗排候选]
  ])
  line((8.82, 3.50), (9.22, 3.50), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (9.22, 2.35), (11.72, 4.65), bg: okc.lighten(92%), c: okc, [
    #small[*交叉编码精排*]\
    #tiny[拼接查询与候选块\ 全层交叉注意力\ 取前 $K_2$ 回填父块]
  ])
  line((11.72, 3.50), (12.12, 3.50), stroke: 0.8pt + okc, mark: arrow(okc))

  unit(draw, (12.12, 2.35), (13.98, 4.65), bg: accent.lighten(90%), c: accent, [
    #small[*受控生成*]\
    #tiny[依证据回答\ 附块引用号\ 缺证据拒答]
  ])

  // 底部分段解耦诊断评测面板 (y: 0.0 .. 1.42)
  line((7.55, 1.75), (4.65, 1.38), stroke: 0.75pt + amb, mark: arrow(amb))
  line((13.00, 1.75), (11.20, 1.38), stroke: 0.75pt + okc, mark: arrow(okc))

  unit(draw, (0.0, 0.0), (6.90, 1.38), bg: amb.lighten(93%), c: amb, [
    #small[*第一段 检索与重排质量解耦评测*]\
    #tiny[测 `Recall@K`、`MRR` 与上下文相关性，排查漏检与噪声混入]
  ])
  unit(draw, (7.30, 0.0), (14.2, 1.38), bg: okc.lighten(93%), c: okc, [
    #small[*第二段 生成事实与切题度解耦评测*]\
    #tiny[测忠实度 `Faithfulness`（逐条核验是否有据可依）与答案切题度]
  ])
})
