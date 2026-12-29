// 稀疏稠密混合粗排、倒数排序融合与交叉编码器两阶段精排漏斗
#import "common.typ": *
#show: page-setup

#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.0, 2.2), (3.4, 4.6), fill-c: slate-f, stroke-c: slate-s, [
    #title-txt(slate-s, [改写后查询])\
    #sub[千万级子块库]\
    #sub[$N = 10^7$]
  ])

  line((3.4, 3.9), (4.4, 5.1), stroke: 0.85pt + orange-s, mark: arr(orange-s))
  line((3.4, 2.9), (4.4, 1.7), stroke: 0.85pt + blue-s, mark: arr(blue-s))

  card(draw, (4.4, 4.2), (8.9, 6.0), fill-c: orange-f, stroke-c: orange-s, [
    #title-txt(orange-s, [BM25 稀疏倒排粗排])\
    #sub[锚定报错码与型号字面]
  ])
  card(draw, (4.4, 0.8), (8.9, 2.6), fill-c: blue-f, stroke-c: blue-s, [
    #title-txt(blue-s, [双编码稠密向量粗排])\
    #sub[捕获零词面重合同义改写]
  ])

  line((8.9, 5.1), (9.8, 3.9), stroke: 0.85pt + orange-s, mark: arr(orange-s))
  line((8.9, 1.7), (9.8, 2.9), stroke: 0.85pt + blue-s, mark: arr(blue-s))

  card(draw, (9.8, 2.1), (13.6, 4.7), fill-c: blue-f, stroke-c: blue-s, [
    #title-txt(blue-s, [RRF 倒数排序融合])\
    #sub[$sum 1 / (60 + "rank"_m)$]\
    #sub[截取前 $K_1 = 100$ 块]
  ])

  line((13.6, 3.4), (14.4, 3.4), stroke: 0.85pt + green-s, mark: arr(green-s))
  card(draw, (14.4, 1.9), (17.6, 4.9), fill-c: green-f, stroke-c: green-s, [
    #title-txt(green-s, [交叉编码精排])\
    #sub[全词元交叉注意力]\
    #sub[11.3 TFLOP 约 28 ms]\
    #sub[选 $K_2 = 8$ 回填父块]
  ])

  card(draw, (4.4, -1.1), (10.8, 0.2), fill-c: slate-f, stroke-c: slate-s, [
    #sub[检索段探针 核算召回率与平均倒数排名]
  ])
  card(draw, (11.2, -1.1), (17.6, 0.2), fill-c: slate-f, stroke-c: green-s, [
    #sub[生成段探针 拆原子断言核验事实忠实度]
  ])
})
