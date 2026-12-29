// 父子块双层重叠切分与命中去重回填机制
#import "common.typ": *
#show: page-setup

#canvas(length: 0.78cm, {
  import draw: *

  card(draw, (0.0, 5.2), (4.6, 7.1), fill-c: slate-f, stroke-c: slate-s, [
    #title-txt(slate-s, [结构化文档解析])\
    #sub[保留标题路径与表格]
  ])
  line((4.6, 6.15), (5.8, 6.15), stroke: 0.85pt + blue-s, mark: arr(blue-s))

  card(draw, (5.8, 5.1), (11.6, 7.2), fill-c: blue-f, stroke-c: blue-s, [
    #title-txt(blue-s, [父块 P0（512 词元）])\
    #sub[完整主语指代与条件语境]
  ])
  card(draw, (12.1, 5.1), (17.5, 7.2), fill-c: slate-f, stroke-c: slate-s, [
    #title-txt(slate-s, [父块 P1（相邻小节）])\
    #sub[另一型号供电规范]
  ])

  line((7.0, 5.1), (3.1, 3.8), stroke: 0.8pt + blue-s, mark: arr(blue-s))
  line((8.7, 5.1), (8.7, 3.8), stroke: 0.8pt + blue-s, mark: arr(blue-s))
  line((10.4, 5.1), (14.3, 3.8), stroke: 0.8pt + blue-s, mark: arr(blue-s))

  card(draw, (0.3, 2.2), (5.9, 3.8), fill-c: green-f, stroke-c: green-s, [
    #title-txt(green-s, [子块 P0_C0（128 词元）])\
    #sub[命中报错码]
  ])
  card(draw, (5.9, 2.2), (11.5, 3.8), fill-c: green-f, stroke-c: green-s, [
    #title-txt(green-s, [子块 P0_C1（重叠 24）])\
    #sub[跨界句同命中]
  ])
  card(draw, (11.5, 2.2), (17.1, 3.8), fill-c: white, stroke-c: slate-s, [
    #title-txt(slate-s, [子块 P0_C2（128 词元）])\
    #sub[建立双路索引]
  ])

  line((3.1, 2.2), (7.2, 1.5), stroke: 0.85pt + green-s, mark: arr(green-s))
  line((8.7, 2.2), (9.6, 1.5), stroke: 0.85pt + green-s, mark: arr(green-s))

  card(draw, (3.2, -0.2), (14.2, 1.5), fill-c: orange-f, stroke-c: orange-s, [
    #title-txt(orange-s, [按映射表去重回填单个父块 P0 送入窗口])\
    #sub[兼顾子块检索锐度与父块完整语境]
  ])
})
