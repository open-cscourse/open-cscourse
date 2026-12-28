// 8.3.2 多级漏斗清洗流水线与留存率演进图
#import "common.typ": *
#show: base

#canvas(length: 1cm, {
  import draw: *

  // 顶部表头标注
  unit(draw, (0.0, 7.15), (3.45, 7.75), bg: grey, c: ink, [#small[*漏斗阶段与累计留存*]])
  unit(draw, (3.65, 7.15), (9.45, 7.75), bg: grey, c: ink, [#small[*核心计算机制与保留保护策略*]])
  unit(draw, (9.65, 7.15), (14.20, 7.75), bg: grey, c: ink, [#small[*本级剥离或剔除的主要噪声*]])

  // 第 0 层 原始多源抓取输入 (y: 6.00..6.92)
  rect((0.00, 6.00), (3.45, 6.92), radius: 0.08, fill: accent.lighten(82%), stroke: 0.8pt + accent)
  content((1.725, 6.46), anchor: "center", align(center)[
    #small[*原始网页与多源归档*]\
    #tiny[留存基准 `100%`（数百 `TB`）]
  ])
  unit(draw, (3.65, 6.00), (9.45, 6.92), bg: white, c: accent, [
    #tiny[聚合 Common Crawl `WARC` 原始响应包、开源代码库、学术论文 `LaTeX` 源与多语言百科归档]
  ])
  unit(draw, (9.65, 6.00), (14.20, 6.92), bg: warn.lighten(93%), c: warn, [
    #tiny[HTTP 非 `200` 错误响应、二进制乱码流、空文档与死链残骸]
  ])

  line((1.725, 6.00), (1.725, 5.72), stroke: 0.8pt + accent, mark: arrow(accent))

  // 第 1 层 DOM 树正文抽取 (y: 4.80..5.72)
  rect((0.12, 4.80), (3.33, 5.72), radius: 0.08, fill: accent.lighten(86%), stroke: 0.8pt + accent)
  content((1.725, 5.26), anchor: "center", align(center)[
    #small[*1. DOM 正文抽取*]\
    #tiny[有效字节约 `32%~38%`]
  ])
  unit(draw, (3.65, 4.80), (9.45, 5.72), bg: white, c: accent, [
    #tiny[`Trafilatura / JusText` 核算块级文本标签比与链接密度，专项保护代码块缩进与数学公式标签]
  ])
  unit(draw, (9.65, 4.80), (14.20, 5.72), bg: warn.lighten(93%), c: warn, [
    #tiny[HTML 标签外壳、顶部导航栏、侧边推荐列表、页脚版权模板与广告脚本]
  ])

  line((1.725, 4.80), (1.725, 4.52), stroke: 0.8pt + accent, mark: arrow(accent))

  // 第 2 层 URL 黑名单与高吞吐语种识别 (y: 3.60..4.52)
  rect((0.24, 3.60), (3.21, 4.52), radius: 0.08, fill: accent.lighten(90%), stroke: 0.8pt + accent)
  content((1.725, 4.06), anchor: "center", align(center)[
    #small[*2. URL 与语种识别*]\
    #tiny[目标语种约 `18%~22%`]
  ])
  unit(draw, (3.65, 3.60), (9.45, 4.52), bg: white, c: accent, [
    #tiny[域名黑名单拦截成人与恶意站点，`fastText` 亚词 $n$-gram 分类器每秒处理数万篇路由语种桶]
  ])
  unit(draw, (9.65, 3.60), (14.20, 4.52), bg: warn.lighten(93%), c: warn, [
    #tiny[违法与恶意钓鱼域名、字符编码损坏乱码页、低置信度混杂语种碎片]
  ])

  line((1.725, 3.60), (1.725, 3.32), stroke: 0.8pt + amb, mark: arrow(amb))

  // 第 3 层 低成本启发式规则过滤 (y: 2.40..3.32)
  rect((0.36, 2.40), (3.09, 3.32), radius: 0.08, fill: amb.lighten(90%), stroke: 0.8pt + amb)
  content((1.725, 2.86), anchor: "center", align(center)[
    #small[*3. 启发式规则筛查*]\
    #tiny[累计留存约 `11%~14%`]
  ])
  unit(draw, (3.65, 2.40), (9.45, 3.32), bg: white, c: amb, [
    #tiny[`Gopher / C4 / FineWeb` 统计阈值检验文档长度、重复行与重复段落占比、句末标点比及停用词覆盖度]
  ])
  unit(draw, (9.65, 2.40), (14.20, 3.32), bg: warn.lighten(93%), c: warn, [
    #tiny[搜索引擎优化（SEO）关键词堆砌农场、商品目录清单、残缺半截短句]
  ])

  line((1.725, 2.40), (1.725, 2.12), stroke: 0.8pt + purp, mark: arrow(purp))

  // 第 4 层 全局去重与评测集去污染 (y: 1.20..2.12)
  rect((0.48, 1.20), (2.97, 2.12), radius: 0.08, fill: purp.lighten(90%), stroke: 0.8pt + purp)
  content((1.725, 1.66), anchor: "center", align(center)[
    #small[*4. 去重与去污染*]\
    #tiny[留存约 `4.0%~5.5%`]
  ])
  unit(draw, (3.65, 1.20), (9.45, 2.12), bg: white, c: purp, [
    #tiny[后缀数组子串去重加 `MinHash-LSH` 跨抓取近似去重，结合高阶 $n$-gram 去污染与 `PII` 占位脱敏]
  ])
  unit(draw, (9.65, 1.20), (14.20, 2.12), bg: warn.lighten(93%), c: warn, [
    #tiny[转载镜像、跨快照重复抓取网页、混入的基准测试原题及明文隐私密钥]
  ])

  line((1.725, 1.20), (1.725, 0.92), stroke: 0.8pt + okc, mark: arrow(okc))

  // 第 5 层 模型质量打分与多样性校准 (y: 0.00..0.92)
  rect((0.60, 0.00), (2.85, 0.92), radius: 0.08, fill: okc.lighten(86%), stroke: 0.85pt + okc)
  content((1.725, 0.46), anchor: "center", align(center)[
    #small[*5. 模型质量精筛*]\
    #tiny[终留 `2.5%~3.5%`]
  ])
  unit(draw, (3.65, 0.00), (9.45, 0.92), bg: okc.lighten(92%), c: okc, [
    #tiny[轻量级 `KenLM` 困惑度分桶与多领域正样本二分类器打分，分层抽样保护口语对话与长链推理多样性]
  ])
  unit(draw, (9.65, 0.00), (14.20, 0.92), bg: warn.lighten(93%), c: warn, [
    #tiny[语义支离破碎的机器拼凑页（同时避免单一百科参考集误伤非正式语体）]
  ])
})
