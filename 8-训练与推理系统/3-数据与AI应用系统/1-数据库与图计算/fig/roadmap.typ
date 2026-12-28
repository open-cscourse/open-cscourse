// 8.3.1 逻辑结构导图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 顶部核心问题横幅 (0..14.2, y: 6.35..7.55)
  unit(draw, (0.0, 6.35), (14.2, 7.55), bg: accent.lighten(90%), c: accent, [
    *核心系统问题*（围绕大模型离线语料入口与在线检索应用入口的数据底座）\
    #tiny[海量结构化记录、百亿级分析列、高维稠密向量与幂律稀疏图如何按提问方式组织索引、守住崩溃一致并实现高吞吐并行计算]
  ])

  // 三条向下的分流箭头
  line((2.25, 6.35), (2.25, 5.85), stroke: 0.85pt + accent, mark: arrow(accent))
  line((7.10, 6.35), (7.10, 5.85), stroke: 0.85pt + amb, mark: arrow(amb))
  line((11.95, 6.35), (11.95, 5.85), stroke: 0.85pt + okc, mark: arrow(okc))

  // 第一栏 应用数据存储与数据库 (x: 0.0 .. 4.50, y: 1.25 .. 5.85)
  rect((0.0, 1.25), (4.50, 5.85), radius: 0.12, fill: soft, stroke: 0.8pt + accent)
  content((2.25, 5.50), anchor: "center", text(weight: "bold", fill: accent, [1. 应用数据存储与数据库]))

  unit(draw, (0.22, 4.02), (4.28, 5.18), bg: white, c: accent, [
    #small[*OLTP 行式存储与查询优化*]\
    #tiny[元组连续存放适配高并发点查更新\ 关系代数谓词下推与代价连接选择]
  ])
  unit(draw, (0.22, 2.72), (4.28, 3.88), bg: white, c: accent, [
    #small[*OLAP 列式存储与批执行*]\
    #tiny[按列连续排布配游程与字典压缩\ 贴合缓存局部性与 SIMD 批扫描]
  ])
  unit(draw, (0.22, 1.42), (4.28, 2.58), bg: accent.lighten(92%), c: accent, [
    #small[*向量数据库与 ANN 索引*]\
    #tiny[克服高维空间划分退化，用 IVF-PQ\ 码本量化与 HNSW 多层图加速检索]
  ])

  // 第二栏 崩溃一致性与存储引擎 (x: 4.85 .. 9.35, y: 1.25 .. 5.85)
  rect((4.85, 1.25), (9.35, 5.85), radius: 0.12, fill: soft, stroke: 0.8pt + amb)
  content((7.10, 5.50), anchor: "center", text(weight: "bold", fill: amb, [2. 崩溃一致性与存储引擎]))

  unit(draw, (5.07, 4.02), (9.13, 5.18), bg: white, c: amb, [
    #small[*缓冲池与 WAL 预写式日志*]\
    #tiny[`Steal/No-Force` 缓冲淘汰与提交\ 先刷日志保原子性与断电持久性]
  ])
  unit(draw, (5.07, 2.72), (9.13, 3.88), bg: white, c: amb, [
    #small[*ARIES 三阶段恢复与检查点*]\
    #tiny[模糊检查点定界，经分析、重做历史\ 与带补偿日志的撤销实现幂等恢复]
  ])
  unit(draw, (5.07, 1.42), (9.13, 2.58), bg: amb.lighten(92%), c: amb, [
    #small[*B+ 树对比 LSM-Tree 引擎*]\
    #tiny[原地页覆写读优对比内存表追加合并\ 布隆过滤器剪枝与读写空间三元权衡]
  ])

  // 第三栏 图计算系统 (x: 9.70 .. 14.20, y: 1.25 .. 5.85)
  rect((9.70, 1.25), (14.20, 5.85), radius: 0.12, fill: soft, stroke: 0.8pt + okc)
  content((11.95, 5.50), anchor: "center", text(weight: "bold", fill: okc, [3. 图计算系统]))

  unit(draw, (9.92, 4.02), (13.98, 5.18), bg: white, c: okc, [
    #small[*自然图瓶颈与 CSR 紧凑布局*]\
    #tiny[幂律超级枢纽倾斜与指针随机访存\ 压缩稀疏行数组加局部性重编号]
  ])
  unit(draw, (9.92, 2.72), (13.98, 3.88), bg: white, c: okc, [
    #small[*顶点中心与 BSP 超步同步*]\
    #tiny[Pregel 顶点局部计算与消息合并\ 全局屏障同步推进多跳迭代收敛]
  ])
  unit(draw, (9.92, 1.42), (13.98, 2.58), bg: okc.lighten(92%), c: okc, [
    #small[*顶点切分 GAS 与 GNN 采样*]\
    #tiny[PowerGraph 镜像拆枢纽消热点\ 图神经网络小批量邻居采样抑爆炸]
  ])

  // 栏目间推进箭头
  line((4.50, 3.55), (4.85, 3.55), stroke: 0.85pt + ink, mark: arrow(ink))
  line((9.35, 3.55), (9.70, 3.55), stroke: 0.85pt + ink, mark: arrow(ink))

  // 底部汇流横幅 (0..14.2, y: 0.0..0.92)
  line((2.25, 1.25), (2.25, 0.92), stroke: 0.75pt + accent, mark: arrow(accent))
  line((7.10, 1.25), (7.10, 0.92), stroke: 0.75pt + amb, mark: arrow(amb))
  line((11.95, 1.25), (11.95, 0.92), stroke: 0.75pt + okc, mark: arrow(okc))

  unit(draw, (0.0, 0.0), (14.2, 0.92), bg: grey, c: ink, [
    #small[*向下游 AI 数据与应用系统输出底座支撑*]\
    #tiny[列式分析支撑 8.3.2 预训练语料统计清洗 | 关系与键值引擎托管 8.3.6 智能体会话状态 | 向量与图检索驱动 8.3.5 RAG 与 GraphRAG]
  ])
})
