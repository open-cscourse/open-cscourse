#import "common.typ": *
#show: fig_page

#canvas(length: 0.78cm, {
  import draw: *

  // Upstream seed sampler
  cbox(draw, (0.0, 1.35), (3.5, 3.65), gry_s, gry_f, [
    *种子编排器*\
    #text(size: 7.4pt)[按权重派发]
  ])

  line((3.5, 2.50), (4.3, 2.50), stroke: 0.95pt + blue_s, mark: arr(blue_s))

  // Tier 1: MinHash + LSH lexical dedup
  cbox(draw, (4.4, 1.35), (8.7, 3.65), blue_s, blue_f, [
    *一级词面去重*\
    #text(size: 7.4pt)[多路 MinHash 与 LSH\ 剔除句式克隆样本]
  ])

  line((8.7, 2.50), (9.5, 2.50), stroke: 0.95pt + blue_s, mark: arr(blue_s))

  // Tier 2: Semantic embedding cluster quota
  cbox(draw, (9.6, 1.35), (13.9, 3.65), grn_s, grn_f, [
    *二级语义限额*\
    #text(size: 7.4pt)[稠密嵌入近邻聚类\ 限制高密簇留存数]
  ])

  line((13.9, 2.50), (14.7, 2.50), stroke: 0.95pt + grn_s, mark: arr(grn_s))

  // Output data lake
  cbox(draw, (14.8, 1.35), (17.75, 3.65), grn_s, grn_f, [
    *合格数据湖*\
    #text(size: 7.4pt)[Parquet 入库]
  ])

  // Saturation feedback loop on top
  line(
    (11.75, 3.65),
    (11.75, 4.90),
    (1.75, 4.90),
    (1.75, 3.65),
    stroke: (paint: org_s, thickness: 1.0pt, dash: "dashed"),
    mark: arr(org_s),
  )
  content((6.75, 5.35), text(size: 7.5pt, weight: "bold", fill: org_s)[回传语义簇饱和度，调低热门簇权重并导向稀疏长尾])

  // Dropped duplicates below
  line((6.55, 1.35), (6.55, 0.70), stroke: 0.85pt + org_s, mark: arr(org_s))
  line((11.75, 1.35), (11.75, 0.70), stroke: 0.85pt + org_s, mark: arr(org_s))
  cbox(draw, (4.8, -0.35), (13.5, 0.65), org_s, org_f, [
    #text(size: 7.4pt, fill: org_s)[*拦截词面克隆与同质套话，保留率 $r_"dedup"$*]
  ])
})
