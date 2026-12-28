// 8.3.2 代理模型领域配比寻优闭环与 PB 级分布式预训练数据处理流水线
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 上半部 领域配比代理寻优闭环 (y: 4.10 .. 7.60)
  rect((0.0, 4.10), (14.2, 7.60), radius: 0.12, fill: soft, stroke: 0.8pt + accent)
  content((7.10, 7.24), anchor: "center", text(weight: "bold", fill: accent, [多源领域配比代理模型寻优与超额损失动态重加权闭环]))

  unit(draw, (0.22, 4.32), (3.30, 6.82), bg: white, c: accent, [
    #small[*多源清洗后领域池*]\
    #tiny[通用网页（规模最大）\ 开源代码与数学推理\ 学术论文与电子书籍\ 多语言百科与优质问答]
  ])

  line((3.30, 5.57), (3.72, 5.57), stroke: 0.8pt + accent, mark: arrow(accent))

  unit(draw, (3.72, 4.32), (7.28, 6.82), bg: white, c: purp, [
    #small[*小规模代理与参考对比*]\
    #tiny[用 `100M~1B` 小模型低成本试训\ 测量各领域验证集对数损失差\ 超额损失 $e_i = max(0, ell_("proxy", i) - ell_("ref", i))$]
  ])

  line((7.28, 5.57), (7.70, 5.57), stroke: 0.8pt + purp, mark: arrow(purp))

  unit(draw, (7.70, 4.32), (11.15, 6.82), bg: white, c: amb, [
    #small[*指数梯度更新与重复上限*]\
    #tiny[$alpha_i <- alpha_i exp(eta dot e_i)$ 归一化平滑\ 自动上调高信息代码与数学比重\ 按数据受限缩放律控重复 $<= 4$ 轮]
  ])

  line((11.15, 5.57), (11.55, 5.57), stroke: 0.8pt + okc, mark: arrow(okc))

  unit(draw, (11.55, 4.32), (13.98, 6.82), bg: okc.lighten(90%), c: okc, [
    #small[*最终混合配比方案*]\
    #tiny[冻结最优领域采样比 $alpha^*$\ 按权重抽取十万亿词元\ 交付 8.1 千卡集群预训练]
  ])

  // 下半部 PB 级分布式流水线物理阶段与资源特征 (y: 0.0 .. 3.80)
  rect((0.0, 0.0), (14.2, 3.80), radius: 0.12, fill: soft, stroke: 0.8pt + okc)
  content((7.10, 3.45), anchor: "center", text(weight: "bold", fill: okc, [PB 级预训练数据处理系统的三阶段分布式执行架构（衔接 4.3.7 与 8.3.1）]))

  // 阶段一 无状态流式解析过滤
  unit(draw, (0.22, 1.00), (4.55, 3.06), bg: white, c: accent, [
    #small[*阶段一 无状态流式解析过滤*]\
    #tiny[对象存储顺序流式拉取 `WARC` 分片\ 进程内融合 `DOM` 抽取、`LID`、\ 启发式规则、`PII` 脱敏与签名提取\ *纯 CPU 计算密集，窄依赖零通信*]
  ])

  line((4.55, 2.03), (4.95, 2.03), stroke: 0.85pt + amb, mark: arrow(amb))

  // 阶段二 全局 Shuffle 去重与倾斜治理
  unit(draw, (4.95, 1.00), (9.25, 3.06), bg: amb.lighten(92%), c: amb, [
    #small[*阶段二 全局 LSH 混洗去重*]\
    #tiny[仅发紧凑 `(doc_id, band_hash)`\ 按条带桶哈希全对全跨网 `Shuffle`\ 热桶长度截断防单机内存溢出\ *宽依赖网络与内存倾斜治理核心*]
  ])

  line((9.25, 2.03), (9.65, 2.03), stroke: 0.85pt + okc, mark: arrow(okc))

  // 阶段三 列式落盘、全局打乱与预分词打包
  unit(draw, (9.65, 1.00), (13.98, 3.06), bg: okc.lighten(90%), c: okc, [
    #small[*阶段三 列式落盘打乱与分词*]\
    #tiny[`Parquet` 列式压缩存正文与元数据\ 文件加缓冲区两级确定性全局打乱\ `BPE` 预分词打包定长 `uint32` 块\ *顺序 I/O 密集，产出内存映射词元*]
  ])

  // 底部全程数据血缘追踪底座
  unit(draw, (0.22, 0.16), (13.98, 0.82), bg: grey, c: ink, [
    #tiny[*全程数据血缘（Data Lineage）底座* 为每份分片记录抓取快照号、原始 `URL`、过滤规则版本、质量分与随机种子以支撑审计回溯]
  ])
})
