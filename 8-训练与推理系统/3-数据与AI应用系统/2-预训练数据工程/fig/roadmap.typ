// 8.3.2 预训练数据工程逻辑结构导图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 顶部核心系统问题横幅 (0..14.2, y: 6.75..7.95)
  unit(draw, (0.0, 6.75), (14.2, 7.95), bg: accent.lighten(90%), c: accent, [
    *核心系统问题*（塑造大模型底层参数知识的离线预训练语料入口）\
    #tiny[如何从数百 TB 充斥网页模板、重复镜像、评测题副本与隐私风险的原始数据中，提炼十万亿词元级高信噪比预训练语料]
  ])

  // 三条向下的分流箭头
  line((2.25, 6.75), (2.25, 6.25), stroke: 0.85pt + accent, mark: arrow(accent))
  line((7.10, 6.75), (7.10, 6.25), stroke: 0.85pt + amb, mark: arrow(amb))
  line((11.95, 6.75), (11.95, 6.25), stroke: 0.85pt + okc, mark: arrow(okc))

  // 第一栏 预训练语料的获取与清洗 (x: 0.0 .. 4.50, y: 1.25 .. 6.25)
  rect((0.0, 1.25), (4.50, 6.25), radius: 0.12, fill: soft, stroke: 0.8pt + accent)
  content((2.25, 5.88), anchor: "center", text(weight: "bold", fill: accent, [1. 预训练语料的获取与清洗]))

  unit(draw, (0.22, 4.30), (4.28, 5.52), bg: white, c: accent, [
    #small[*多源抓取归档与网页噪声*]\
    #tiny[`WARC/WET` 网页、代码库与论文\ 八九成原始网页含模板与垃圾噪声]
  ])
  unit(draw, (0.22, 2.86), (4.28, 4.12), bg: white, c: accent, [
    #small[*DOM 抽取与语种启发过滤*]\
    #tiny[文本标签密度抽取并保留公式代码\ `fastText` 语种识别配启发式规则]
  ])
  unit(draw, (0.22, 1.42), (4.28, 2.68), bg: accent.lighten(92%), c: accent, [
    #small[*模型质量打分与分布多样性*]\
    #tiny[轻量困惑度分桶与二分类质量筛选\ 防范单一百科偏好误伤对话与推理]
  ])

  // 第二栏 去重、污染检测与安全过滤 (x: 4.85 .. 9.35, y: 1.25 .. 6.25)
  rect((4.85, 1.25), (9.35, 6.25), radius: 0.12, fill: soft, stroke: 0.8pt + amb)
  content((7.10, 5.88), anchor: "center", text(weight: "bold", fill: amb, [2. 去重、污染检测与安全过滤]))

  unit(draw, (5.07, 4.30), (9.13, 5.52), bg: white, c: amb, [
    #small[*重复危害与精确子串去重*]\
    #tiny[抑制算力浪费、逐字背诵与验证失真\ 后缀数组与滚动哈希消除重复片段]
  ])
  unit(draw, (5.07, 2.86), (9.13, 4.12), bg: white, c: amb, [
    #small[*MinHash-LSH 近似文档去重*]\
    #tiny[$n$-gram 杰卡德相似度与最小哈希\ 条带化 S 曲线碰撞加连通分量裁剪]
  ])
  unit(draw, (5.07, 1.42), (9.13, 2.68), bg: amb.lighten(92%), c: amb, [
    #small[*去污染与 PII 安全过滤*]\
    #tiny[高阶 $n$-gram 与嵌入近邻护评测尺\ 个人身份占位替换与有害内容拦截]
  ])

  // 第三栏 数据配比与大规模处理流水线 (x: 9.70 .. 14.20, y: 1.25 .. 6.25)
  rect((9.70, 1.25), (14.20, 6.25), radius: 0.12, fill: soft, stroke: 0.8pt + okc)
  content((11.95, 5.88), anchor: "center", text(weight: "bold", fill: okc, [3. 数据配比与大规模处理流水线]))

  unit(draw, (9.92, 4.30), (13.98, 5.52), bg: white, c: okc, [
    #small[*领域正向迁移与数据受限缩放*]\
    #tiny[代码数学语料增强逻辑链条推理\ 稀缺数据多轮重复边际收益衰减]
  ])
  unit(draw, (9.92, 2.86), (13.98, 4.12), bg: white, c: okc, [
    #small[*代理模型与超额损失动态配比*]\
    #tiny[小模型网格寻优与 `DoReMi` 重加权\ 按领域超额损失上调难学领域比重]
  ])
  unit(draw, (9.92, 1.42), (13.98, 2.68), bg: okc.lighten(92%), c: okc, [
    #small[*PB 级分布式执行与血缘追踪*]\
    #tiny[无状态流式融合加全局混洗去重\ `Parquet` 分片、全局打乱与血缘账]
  ])

  // 栏目间推进箭头
  line((4.50, 3.75), (4.85, 3.75), stroke: 0.85pt + ink, mark: arrow(ink))
  line((9.35, 3.75), (9.70, 3.75), stroke: 0.85pt + ink, mark: arrow(ink))

  // 底部汇流横幅 (0..14.2, y: 0.0..0.95)
  line((2.25, 1.25), (2.25, 0.95), stroke: 0.75pt + accent, mark: arrow(accent))
  line((7.10, 1.25), (7.10, 0.95), stroke: 0.75pt + amb, mark: arrow(amb))
  line((11.95, 1.25), (11.95, 0.95), stroke: 0.75pt + okc, mark: arrow(okc))

  unit(draw, (0.0, 0.0), (14.2, 0.95), bg: grey, c: ink, [
    #small[*承上启下的系统坐标*]\
    #tiny[依托 4.3.7 分布式计算与 8.3.1 列式存储 | 供给 8.1 大规模预训练词元流 | 衔接 8.3.3 合成数据并守卫 8.3.4 基准评测有效性]
  ])
})
